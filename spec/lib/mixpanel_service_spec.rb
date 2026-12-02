require "rails_helper"

describe MixpanelService do
  context "Testing concurrency" do
    let!(:procs) { [] }  # We maintain a list of procs because the internal the mutex prevents direct invocation
    before do
      ENV["MIXPANEL_TOKEN"] = "123"

      # We are not testing the tracker - so we mock bypass it.
      allow_any_instance_of(Mixpanel::Tracker).to receive(:track).and_wrap_original do |method, distinct_id, event_name, data|
        proc = method.receiver.instance_variable_get(:@sink)
        procs << proc do
          proc.call(distinct_id, event_name, data)
        end
      end

      # Force the singleton to reevaluate
      MixpanelService.remove_instance_variable(:@singleton__instance__)
    end

    it "uses a scheduled task to send buffered events to the server later" do
      expect_any_instance_of(Mixpanel::BufferedConsumer).to receive(:send!).once.with("abcde", "test_event")
      expect_any_instance_of(Mixpanel::BufferedConsumer).to receive(:flush).once

      # We will mock things so that scheduled tasks will execute immediately
      allow_any_instance_of(Concurrent::ScheduledTask).to receive(:execute).and_wrap_original do |method|
        expect(method.receiver.instance_variable_get(:@delay)).to eq 5
        proc = method.receiver.instance_variable_get(:@task)
        procs << proc
      end

      MixpanelService.instance.run(
        distinct_id: "abcde",
        event_name: "test_event",
        data: {test: "OK"}
      )

      while procs.any?
        procs.pop.call
      end
    end

    it "sends events to mixpanel once the buffer is full" do
      # For this test, we reset the buffer size from 50 to 2.
      stub_const "MixpanelService::MAX_BUFFER_SIZE", 2

      expect_any_instance_of(Mixpanel::BufferedConsumer).to receive(:send!).twice.with("abcde", "test_event")
      expect_any_instance_of(Mixpanel::BufferedConsumer).to receive(:flush).once

      # We don't actually want the scheduled task to run at all in this case - but it should be called twice
      # (It is not called that third time when the buffer is full)
      expect(MixpanelService.instance).to receive(:init_flusher).exactly(2).times

      3.times do
        MixpanelService.instance.run(
          distinct_id: "abcde",
          event_name: "test_event",
          data: {test: "OK"}
        )
      end

      while procs.any?
        procs.pop.call
      end
    end
  end

  context "Testing the tracker" do
    let(:fake_consumer) { double("mixpanel buffered consumer") }
    let(:fake_tracker) { double("mixpanel tracker") }

    before do
      allow(fake_consumer).to receive(:send!)
      allow(fake_tracker).to receive(:track)
      MixpanelService.instance.instance_variable_set(:@consumer, fake_consumer)
      MixpanelService.instance.instance_variable_set(:@tracker, fake_tracker)
    end

    after do
      MixpanelService.instance.remove_instance_variable(:@consumer)
      MixpanelService.instance.remove_instance_variable(:@tracker)
    end

    context "when called as a singleton" do
      describe "#instance" do
        it "returns the instance" do
          expect(MixpanelService.instance).to be_a_kind_of(MixpanelService)
          expect(MixpanelService.instance).to equal(MixpanelService.instance)
        end
      end

      describe "#run" do
        let(:sent_params) do
          {
            distinct_id: "abcde",
            event_name: "test_event",
            data: {test: "OK"}
          }
        end
        let(:expected_params) { ["abcde", "test_event", {test: "OK"}] }

        it "calls the internal tracker with expected parameters" do
          MixpanelService.instance.run(**sent_params)
          expect(fake_tracker).to have_received(:track).with(*expected_params)
        end
      end
    end

    context "when called as a service module" do
      let(:distinct_id) { "99991234" }
      let(:event_name) { "test_event" }

      let(:bare_request) { ActionDispatch::Request.new({}) }

      before do
        allow(bare_request).to receive(:referrer).and_return("http://test-host.dev/remove-me/referred")
        allow(bare_request).to receive(:path).and_return("/remove-me/resource")
        allow(bare_request).to receive(:fullpath).and_return("/remove-me/resource?other_field=whatever")
      end

      describe "#send_event" do
        context "asynchronously" do
          let(:stubbed_tracker) {
            Mixpanel::Tracker.new("a_non_functional_mixpanel_key") do |type, message|
              fake_consumer.send!(type, message)
            end
          }

          before do
            MixpanelService.instance.instance_variable_set(:@tracker, stubbed_tracker)
          end

          it "sends them in a separate thread" do
            MixpanelService.send_event(distinct_id: distinct_id, event_name: event_name)
            expect(fake_consumer).to have_received(:send!).with(:event, any_args)
          end
        end

        context "with a non-default locale" do
          it "uses the current I18n locale" do
            I18n.with_locale(:es) do
              MixpanelService.send_event(distinct_id: "123", event_name: "page_view")
            end
            expect(fake_tracker).to have_received(:track).with(
              "123", "page_view", hash_including(locale: :es)
            )
          end
        end

        context "tracking information" do
          let(:chrome_on_mac_user_agent) do
            "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36"
          end

          it "tracks the event with record, controller, and other information" do
            screener = create(:screener, state: LocationData::States::NORTH_CAROLINA, county: "Durham County", source: "duckduckmonkey")
            controller_double = instance_double(HomepageController)
            allow(controller_double).to receive(:class).and_return HomepageController
            allow(controller_double).to receive(:action_name).and_return "index"
            allow(controller_double).to receive(:utms_and_referrer).and_return({referrer: "duckduckshrimp.com", utm_source: "duckduckshrimp", utm_medium: nil})
            allow(controller_double).to receive(:request).and_return(instance_double(ActionDispatch::Request, user_agent: chrome_on_mac_user_agent))

            MixpanelService.send_event(
              distinct_id: "123",
              event_name: "page_view",
              record: screener,
              controller: controller_double
            )
            expect(fake_tracker).to have_received(:track).with(
              "123",
              "page_view",
              {
                record_type: "Screener",
                record_id: screener.id,
                screener_state: LocationData::States::NORTH_CAROLINA,
                controller_name: "Homepage",
                controller_action: "HomepageController#index",
                browser: "Chrome",
                os: "macOS",
                device: "desktop",
                locale: :en,
                referrer: "duckduckshrimp.com",
                utm_source: "duckduckshrimp",
                source: "duckduckmonkey"
              }
            )
          end

          it "sends custom data with the rest of the event data" do
            controller_double = instance_double(HomepageController)
            allow(controller_double).to receive(:class).and_return HomepageController
            allow(controller_double).to receive(:action_name).and_return "update"
            allow(controller_double).to receive(:utms_and_referrer).and_return({})
            allow(controller_double).to receive(:request).and_return(instance_double(ActionDispatch::Request, user_agent: chrome_on_mac_user_agent))

            MixpanelService.send_event(
              distinct_id: "123",
              event_name: "page_submit",
              data: {state: "NC"},
              controller: controller_double
            )
            expect(fake_tracker).to have_received(:track).with(
              "123",
              "page_submit",
              hash_including(
                state: "NC",
                controller_name: "Homepage",
                locale: :en
              )
            )
          end

          it "sends the event with the traffic type when the request is from a client" do
            MixpanelService.send_event(
              distinct_id: "123",
              event_name: "page_view",
              request: instance_double(ActionDispatch::Request, user_agent: chrome_on_mac_user_agent, headers: {})
            )
            expect(fake_tracker).to have_received(:track).with(
              "123", "page_view", hash_including(traffic_type: "client")
            )
          end

          it "does not send the event when the request is from a scanner" do
            MixpanelService.send_event(
              distinct_id: "123",
              event_name: "page_view",
              request: instance_double(ActionDispatch::Request, user_agent: "Nessus", headers: {})
            )
            expect(fake_tracker).not_to have_received(:track)
          end

          it "does not send the event when the request has a scanner header" do
            MixpanelService.send_event(
              distinct_id: "123",
              event_name: "page_view",
              request: ActionDispatch::TestRequest.create(
                "HTTP_USER_AGENT" => chrome_on_mac_user_agent,
                "HTTP_X_TENABLE_WAS_SCAN_ID" => "abc-123"
              )
            )
            expect(fake_tracker).not_to have_received(:track)
          end

          it "does not send the event when the request is from a bot" do
            MixpanelService.send_event(
              distinct_id: "123",
              event_name: "page_view",
              request: instance_double(ActionDispatch::Request, user_agent: "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)", headers: {})
            )
            expect(fake_tracker).not_to have_received(:track)
          end

          it "omits the traffic type when no request is given" do
            MixpanelService.send_event(distinct_id: "123", event_name: "page_view")
            expect(fake_tracker).to have_received(:track).with(
              "123", "page_view", hash_excluding(:traffic_type)
            )
          end

          describe "#browser_data" do
            it "categorizes a mobile Safari user agent as mobile" do
              iphone_user_agent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

              expect(MixpanelService.send(:browser_data, iphone_user_agent)).to eq(
                browser: "Safari", os: "iOS (iPhone)", device: "mobile"
              )
            end

            it "falls back to sensible defaults for a blank user agent" do
              expect(MixpanelService.send(:browser_data, nil)).to eq(
                browser: "Unknown Browser", os: "Unknown", device: "desktop"
              )
            end
          end

          describe "#traffic_type" do
            def request_with(user_agent, headers = {})
              ActionDispatch::TestRequest.create("HTTP_USER_AGENT" => user_agent).tap do |request|
                headers.each { |name, value| request.headers[name] = value }
              end
            end

            it "tags a regular browser as client" do
              expect(MixpanelService.traffic_type(request_with(chrome_on_mac_user_agent))).to eq "client"
            end

            it "tags a known scanner user agent as scanner_ua" do
              expect(MixpanelService.traffic_type(request_with("Mozilla/5.0 (compatible; Nessus)"))).to eq "scanner_ua"
            end

            it "matches scanner user agents case-insensitively" do
              expect(MixpanelService.traffic_type(request_with("ELB-HealthChecker/2.0"))).to eq "scanner_ua"
              expect(MixpanelService.traffic_type(request_with("elb-healthchecker/2.0"))).to eq "scanner_ua"
            end

            it "tags a request with the Tenable scan ID header as scanner_header" do
              # Tenable probes can replace the User-Agent with an attack payload
              payload = %("><img src=x onerror=tnbwas_2r0q5c>)
              expect(MixpanelService.traffic_type(request_with(payload, "X-Tenable-Was-Scan-Id" => "abc-123"))).to eq "scanner_header"
            end

            it "matches the Tenable scan ID header case-insensitively" do
              expect(MixpanelService.traffic_type(request_with(chrome_on_mac_user_agent, "x-tenable-was-scan-id" => "abc-123"))).to eq "scanner_header"
            end

            it "tags the custom Tenable user agent as scanner_ua" do
              tenable_ua = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/149.0.7797.0 Safari/537.36 TenableWAS-CfA"
              expect(MixpanelService.traffic_type(request_with(tenable_ua))).to eq "scanner_ua"
            end

            it "tags a non-scanner crawler as bot" do
              googlebot = "Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)"
              expect(MixpanelService.traffic_type(request_with(googlebot))).to eq "bot"
            end

            it "tags a blank user agent as bot" do
              expect(MixpanelService.traffic_type(request_with(nil))).to eq "bot"
            end
          end
        end
      end
    end
  end

  describe ".enabled?" do
    before do
      allow(ENV).to receive(:[]).and_call_original
      allow(ENV).to receive(:[]).with("MIXPANEL_TOKEN").and_return("a_token")
    end

    it "is true when MIXPANEL_TOKEN is set" do
      expect(MixpanelService.enabled?).to be true
    end

    it "is false when MIXPANEL_TOKEN is not set" do
      allow(ENV).to receive(:[]).with("MIXPANEL_TOKEN").and_return(nil)

      expect(MixpanelService.enabled?).to be false
    end
  end

  context "when Mixpanel is disabled" do
    before do
      allow(MixpanelService).to receive(:enabled?).and_return(false)
      MixpanelService.remove_instance_variable(:@singleton__instance__) if MixpanelService.instance_variable_defined?(:@singleton__instance__)
    end

    after do
      MixpanelService.remove_instance_variable(:@singleton__instance__)
    end

    it "does not create a tracker, send an event, or throw an error" do
      expect(Mixpanel::Tracker).not_to receive(:new)
      expect(Rails.logger).not_to receive(:error)

      MixpanelService.send_event(distinct_id: "abcde", event_name: "page_view")
    end
  end
end
