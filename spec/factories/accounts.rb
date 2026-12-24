# frozen_string_literal: true

FactoryBot.define do
  factory :account do
    sequence(:name) { |n| "Account #{n}" }
    sequence(:subdomain) { |n| "account-#{n}.example.com" }
    status { 'active' }
    domain { 'test.com' }
    support_email { 'support@test.com' }
  end
end
