# frozen_string_literal: true

module Spree
  module Pos
    # Links an external OAuth identity (e.g. Google `sub`) to an AdminUser so
    # they can sign in with that provider without altering Spree's core table.
    class OauthIdentity < Record
      self.table_name = 'spree_pos_oauth_identities'
      has_prefix_id :posoauth

      PROVIDERS = %w[google].freeze

      belongs_to :admin_user, class_name: staff_class_name

      validates :provider, presence: true, inclusion: { in: PROVIDERS }
      validates :uid, presence: true, length: { maximum: 255 }, uniqueness: { scope: :provider }
      validates :email, presence: true, length: { maximum: 255 }
      validates :admin_user_id, uniqueness: { scope: :provider }
      validates :linked_at, presence: true

      before_validation :normalize_fields

      scope :for_provider, ->(provider) { where(provider: provider.to_s) }

      private

      def normalize_fields
        self.provider = provider.to_s.strip.downcase
        self.uid = uid.to_s.strip
        self.email = email.to_s.strip.downcase
        self.linked_at ||= Time.current
      end
    end
  end
end
