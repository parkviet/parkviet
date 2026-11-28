# frozen_string_literal: true

module Spree
  module Stores
    # Opens another store beside the existing ones — a restaurant next to a
    # retail shop — with its own catalog, orders, payment methods and
    # settings, managed from the same dashboard. Built the way first-run setup
    # builds the default store: the per-store seeds, then the country-shaped
    # defaults. The owner gets the store's admin role, which is what lists it
    # in their store switcher. Never marks the store as default.
    module CreateAdditional
      IMPERIAL_COUNTRIES = %w[US LR MM].freeze
      COUNTRY_TIMEZONES = {
        'VN' => 'Asia/Ho_Chi_Minh'
      }.freeze

      module_function

      # @param owner [Spree::AdminUser] becomes the new store's admin
      # @param country [Spree::Country] where the store sells from
      # @param attributes [Hash] Spree::Store attributes: name, url and the
      #   email addresses
      # @return [Spree::Store]
      def call(owner:, country:, attributes:, locale: nil, currency: nil)
        ApplicationRecord.transaction do
          store_attrs = default_preferences_for(country).merge(
            attributes.symbolize_keys,
            default: false,
            default_country_code: country.iso
          )
          store = Spree::Store.create!(store_attrs)

          Spree::Seeds::StoreResources.call(store: store)
          Spree::Stores::ProvisionDefaults.call(store: store, country: country, locale: locale, currency: currency)
          Spree::Pos::TaxCategories.seed!(store) if country.iso == 'VN'
          store.add_user(owner)

          store.reload
        end
      end

      def default_preferences_for(country)
        iso = country.iso.to_s.upcase
        prefs = if IMPERIAL_COUNTRIES.include?(iso)
                  { preferred_unit_system: 'imperial', preferred_weight_unit: 'lb' }
                else
                  { preferred_unit_system: 'metric', preferred_weight_unit: 'g' }
                end
        timezone = COUNTRY_TIMEZONES[iso]
        prefs[:preferred_timezone] = timezone if timezone
        prefs
      end
    end
  end
end
