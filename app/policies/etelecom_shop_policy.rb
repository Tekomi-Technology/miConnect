class EtelecomShopPolicy < ApplicationPolicy
  %i[show? update? destroy?].each do |action|
    define_method(action) { @account_user.administrator? }
  end

  # Every agent signs their own softphone in to their own extension.
  def sip_credentials?
    true
  end
end
