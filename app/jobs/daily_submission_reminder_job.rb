class DailySubmissionReminderJob < ApplicationJob
  queue_as :default

  def perform
    return if ENV["SUNSET_MODE_ENABLED"] == "true"

    time_zone = "America/Los_Angeles"

    signed_at_range =
      Time.use_zone(time_zone) do
        Rails.env.production? ? 7.days.ago.all_day : Date.yesterday.all_day
      end

    screeners = Screener.where(signed_at: signed_at_range).where.not(email: [nil, ""])
      .where.not(id: OutgoingEmail.where(email_type: :submission_reminder).where.not(sent_at: nil).select(:screener_id))

    Rails.logger.info "Found #{screeners.count} screeners with email addresses signed #{signed_at_range.begin.to_date}"

    screeners.find_each do |screener|
      Rails.logger.info "Processing screener #{screener.id} for submission reminder"
      outgoing_email = OutgoingEmail.create!(screener: screener, email: screener.email, email_type: :submission_reminder)
      begin
        SubmissionReminderMailer.send_reminder(outgoing_email: outgoing_email).deliver_now
        outgoing_email.update(sent_at: DateTime.now)
        Rails.logger.info "Processed screener #{screener.id} for submission reminder. Sent email #{outgoing_email.id}."
      rescue Aws::SESV2::Errors::AccessDeniedException
        Rails.logger.warn("SES access denied for screener #{screener.id}")
        next
      rescue => e
        Rails.logger.error "Failed sending submission reminder for screener #{screener.id}: #{e.class}"
        next
      end
    end
  end
end
