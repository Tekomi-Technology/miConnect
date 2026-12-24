class EtelecomShopPolicy < ApplicationPolicy
  %i[show? update? destroy?].each do |action|
    define_method(action) { @account_user.administrator? }
  end
end
