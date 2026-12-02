require "singleton"

class MixpanelService
  MAX_BUFFER_SIZE = 50
  FLUSH_DELAY = 5
  SCANNER_USER_AGENTS = /securityagent|nessus|tenable|datadog|ELB-HealthChecker/i
  # Tenable Web App Scanning sends this on its probes, including ones that
  # replace the User-Agent with an attack payload.
  SCANNER_HEADER = "X-Tenable-Was-Scan-Id"

  include Singleton

  def initialize
    return unless self.class.enabled?

    @buffer = []
    @mutex = Mutex.new

    @tracker = Mixpanel::Tracker.new(ENV["MIXPANEL_TOKEN"]) do |type, message|
      buffer_event_for_send(type, message)
    end
  end

  def run(distinct_id:, event_name:, data: {})
    return if @tracker.nil?

    @tracker.track(distinct_id, event_name, data)
  rescue => err
    Rails.logger.error "Error tracking Mixpanel analytics event #{err}"
  end

  private

  def buffer_event_for_send(type, message)
    buffer = nil
    @mutex.synchronize do
      buffer = @buffer
      buffer << [type, message]
      @flusher&.cancel
      if buffer.length < MAX_BUFFER_SIZE
        init_flusher
        return
      else
        @buffer = []
      end
    end
    if buffer.length >= MAX_BUFFER_SIZE
      send_buffered_events_to_mixpanel(buffer)
    end
  end

  def init_flusher
    @flusher = Concurrent::ScheduledTask.new(FLUSH_DELAY) do
      buffer = nil
      @mutex.synchronize do
        buffer = @buffer
        @buffer = []
      end
      send_buffered_events_to_mixpanel(buffer)
    end
    @flusher.execute
  end

  def send_buffered_events_to_mixpanel(buffer)
    consumer = Mixpanel::BufferedConsumer.new(nil, nil, nil, MAX_BUFFER_SIZE + 1)
    buffer.each do |type, message|
      consumer.send!(type, message)
    end
    consumer.flush
  end

  class << self
    # Mixpanel runs only when MIXPANEL_TOKEN is set. This covers both the server-side
    # events here and the browser snippet in the layout.
    def enabled?
      ENV["MIXPANEL_TOKEN"].present?
    end

    def send_event(distinct_id:, event_name:, data: {}, record: nil, controller: nil, request: nil)
      event_data = {
        locale: I18n.locale
      }

      if record
        record_data = {
          record_type: record.class.to_s,
          record_id: record.id,
          **record_specific_data(record)
        }
        event_data.merge!(record_data)
      end

      if controller
        controller_data = {
          controller_name: controller.class.name&.sub("Controller", ""),
          controller_action: "#{controller.class.name}##{controller.action_name}",
          **browser_data(controller.request.user_agent),
          **controller.utms_and_referrer.compact
        }
        event_data.merge!(controller_data)
      end

      event_data.merge!(data)
      event_data[:traffic_type] = traffic_type(request) if request
      return if event_data[:traffic_type] && event_data[:traffic_type] != "client"

      MixpanelService.instance.run(
        distinct_id: distinct_id,
        event_name: event_name,
        data: event_data
      )
    end

    def record_specific_data(record)
      case record.class.name
      when Screener.name
        {
          screener_state: record.state,
          source: record.source
        }.compact
      else
        {}
      end
    end

    def browser_data(user_agent)
      browser = Browser.new(user_agent)
      device = if browser.device.mobile?
        "mobile"
      elsif browser.device.tablet?
        "tablet"
      else
        "desktop"
      end

      {
        browser: browser.name,
        os: browser.platform.name,
        device: device
      }
    end

    def traffic_type(request)
      user_agent = request&.user_agent.to_s
      return "scanner_ua" if SCANNER_USER_AGENTS.match?(user_agent)
      return "scanner_header" if request&.headers&.key?(SCANNER_HEADER)
      return "bot" if Browser.new(user_agent).bot?

      "client"
    end
  end
end
