# frozen_string_literal: true

class CreateSpreePosOauthIdentities < ActiveRecord::Migration[8.1]
  def change
    create_table :spree_pos_oauth_identities do |t|
      t.references :admin_user, null: false, foreign_key: { to_table: :spree_admin_users }
      t.string :provider, null: false, limit: 32
      t.string :uid, null: false, limit: 255
      t.string :email, null: false, limit: 255
      t.string :name, limit: 255
      t.string :avatar_url, limit: 1024
      t.datetime :linked_at, null: false

      t.timestamps
    end

    add_index :spree_pos_oauth_identities, %i[provider uid], unique: true, name: 'idx_pos_oauth_identities_provider_uid'
    add_index :spree_pos_oauth_identities, %i[admin_user_id provider], unique: true, name: 'idx_pos_oauth_identities_user_provider'
  end
end
