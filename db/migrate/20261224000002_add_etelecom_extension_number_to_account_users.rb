class AddEtelecomExtensionNumberToAccountUsers < ActiveRecord::Migration[7.2]
  def change
    # The eTelecom extension the agent's softphone signs in with for Zalo OA calls through eTelecom.
    add_column :account_users, :etelecom_extension_number, :string
  end
end
