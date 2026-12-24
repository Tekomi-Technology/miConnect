class ZaloOa::BackfillAllJob < ApplicationJob
  queue_as :scheduled_jobs

  def perform
    # Backfill reads Zalo's conversation API with our own token, which eTelecom-connected OAs don't have.
    Channel::ZaloOa.where(provider: 'direct').find_each { |channel| ZaloOa::BackfillJob.perform_later(channel.id) }
  end
end
