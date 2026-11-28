# frozen_string_literal: true

module Spree
  module Pos
    module Onboarding
      # Seeds realistic sample data for a freshly onboarded branch based on its
      # primary business profile: categories, products (with stock and prices),
      # customers, completed sample orders, and industry-specific settings
      # (floor plans / tables / rooms, modifiers, happy-hour schedules, timed
      # rate plans) matching the modules active on the branch.
      class SampleData
        CONFIG_PATH = Rails.root.join('config/pos/sample_data.yml')

        SAMPLE_CUSTOMERS = [
          { name: 'Nguyễn Minh Anh', phone: '0901234001' },
          { name: 'Trần Quốc Bảo', phone: '0901234002' }
        ].freeze

        def self.catalog
          @catalog ||= YAML.safe_load_file(CONFIG_PATH).fetch('profiles').freeze
        end

        def self.definition_for(profile_key)
          catalog[profile_key.to_s] || catalog.fetch('khac')
        end

        def self.call(store:, branch:, actor:, profile_key:, register: nil)
          new(store: store, branch: branch, actor: actor, profile_key: profile_key.to_s, register: register).call
        end

        def initialize(store:, branch:, actor:, profile_key:, register:)
          @store = store
          @branch = branch
          @actor = actor
          @profile_key = profile_key
          @register = register
          @definition = self.class.definition_for(profile_key)
          @modules = ModulePolicy.for_branch(branch)
          @currency = store.default_currency.presence || 'VND'
          @channel = SalesChannel.ensure!(store)
        end

        def call
          summary = nil
          Spree::Events.disable do
            categories = seed_categories
            modifier_groups = seed_modifiers
            products = seed_products(categories, modifier_groups)
            areas, resources = seed_floor_plan
            menu_schedules = seed_menu_schedules(products)
            rate_plans = seed_rate_plans(products)
            customers = seed_customers
            orders_count = seed_orders(products, customers, resources)

            summary = {
              profile_key: @profile_key,
              categories: categories.size,
              products: products.size,
              orders: orders_count,
              customers: customers.size,
              areas: areas.size,
              resources: resources.size,
              modifier_groups: modifier_groups.size,
              menu_schedules: menu_schedules.size,
              rate_plans: rate_plans.size
            }
          end

          AuditEntry.record!(store: @store, actor: @actor, action: 'onboarding.sample_data', subject: @branch, metadata: summary)
          summary
        end

        private

        def fnb_menu?
          @modules['fnb.menu'] == true
        end

        def tables_or_resources?
          @modules['fnb.tables'] == true || @modules['resources'] == true
        end

        def seed_categories
          top_level = Spree::Category.where(store_id: @store.id, parent_id: nil).to_a
          Array(@definition['categories']).each_with_object({}) do |entry, map|
            name = entry.fetch('name')
            map[name] = top_level.find { |row| row.name == name } || Spree::Category.create!(store: @store, name: name)
          end
        end

        def seed_modifiers
          return [] unless fnb_menu?

          Array(@definition['modifiers']).map do |entry|
            group = ModifierGroup.create!(
              store: @store,
              name: entry.fetch('name'),
              min_select: entry.fetch('min_select', 0),
              max_select: entry.fetch('max_select', 1)
            )
            Array(entry['options']).each_with_index do |opt, index|
              group.modifier_options.create!(
                name: opt.fetch('name'),
                price_delta: opt.fetch('price_delta', 0),
                position: index,
                default_selected: opt['default'] == true
              )
            end
            group
          end
        end

        def prepared_product_type
          return nil unless fnb_menu?

          @prepared_product_type ||= begin
            prepared_name = ProductKinds::NAMES['prepared']
            Spree::ProductType.where(store_id: @store.id).to_a.find { |type| ProductKinds.kind_of(type.name) == 'prepared' } ||
              Spree::ProductType.create!(store: @store, name: prepared_name)
          end
        end

        def seed_products(categories, modifier_groups)
          food_tax = Spree::TaxCategory.find_by(store_id: @store.id, tax_code: 'deduction.vat_8')
          drink_tax = Spree::TaxCategory.find_by(store_id: @store.id, tax_code: 'deduction.vat_10')
          cup_labels = @modules['fnb.cup_label'] == true
          created = []

          Array(@definition['categories']).each do |cat_entry|
            category = categories[cat_entry.fetch('name')]
            Array(cat_entry['products']).each do |row|
              is_bar = row['bar'] == true
              is_service = row['service'] == true
              sku = unique_sku(row.fetch('sku'))

              product = Spree::Product.new(
                store: @store,
                name: row.fetch('name'),
                status: 'active',
                product_type: is_service ? nil : prepared_product_type
              )
              product.tax_category = is_bar ? (drink_tax || food_tax) : food_tax if food_tax || drink_tax
              variant = product.build_default_variant(sku: sku)
              variant.product = product
              product.save!

              product.default_variant.set_price(@currency, row.fetch('price'))
              @branch.stock_location.restock(product.default_variant, row.fetch('stock', 50))
              Spree::ProductPublication.find_or_create_by!(product: product, channel: @channel)
              BranchProduct.create!(branch: @branch, product: product)
              product.product_categories.create!(category: category) if category

              if fnb_menu? && is_bar
                ProductSetting.create!(
                  store: @store,
                  product: product,
                  kitchen_category: Kitchen::Defaults::BAR_CATEGORY,
                  cup_label: cup_labels && row['cup_label'] == true
                )
              end

              attach_modifiers(product, modifier_groups, is_bar: is_bar) if fnb_menu? && modifier_groups.any? && !is_service
              created << { product: product, price: row.fetch('price'), bar: is_bar, service: is_service }
            end
          end

          created
        end

        def unique_sku(base)
          scope = Spree::Variant.joins(:product).where(spree_products: { store_id: @store.id })
          return base unless scope.exists?(sku: base)

          suffix = 2
          suffix += 1 while scope.exists?(sku: "#{base}-#{suffix}")
          "#{base}-#{suffix}"
        end

        def attach_modifiers(product, modifier_groups, is_bar:)
          groups = if is_bar
                     modifier_groups.select { |g| g.name.match?(/đá|đường|topping|size/i) }
                   else
                     modifier_groups.reject { |g| g.name.match?(/đá|đường|topping/i) }
                   end
          groups.each_with_index do |group, position|
            ProductModifierGroup.create!(product: product, modifier_group: group, position: position)
          end
        end

        def seed_floor_plan
          return [[], []] unless tables_or_resources?

          area_defs = Array(@definition['areas'])
          return [[], []] if area_defs.empty?

          areas = []
          resources = []
          area_defs.each_with_index do |entry, area_index|
            area = Area.create!(
              store: @store,
              branch: @branch,
              name: entry.fetch('name'),
              position: area_index,
              floor_width: 24,
              floor_height: 16
            )
            areas << area

            count = entry.fetch('count', 4).to_i
            kind = entry.fetch('kind', 'table')
            prefix = entry.fetch('prefix', 'Bàn')
            capacity = entry.fetch('capacity', 4).to_i
            count.times do |index|
              resources << Resource.create!(
                store: @store,
                branch: @branch,
                area: area,
                kind: kind,
                name: "#{prefix} #{index + 1}",
                capacity: capacity,
                shape: index.even? ? 'rect' : 'round',
                x: ((index % 3) * 7) + 1,
                y: ((index / 3) * 7) + 1,
                w: 5,
                h: 5,
                position: index
              )
            end
          end

          [areas, resources]
        end

        def seed_menu_schedules(products)
          return [] unless fnb_menu?

          cfg = @definition['menu_schedule']
          return [] if cfg.blank?

          candidates = products.select { |row| row[:bar] }.first(2)
          candidates = products.first(2) if candidates.empty?
          return [] if candidates.empty?

          schedule = MenuSchedule.create!(
            store: @store,
            branch: @branch,
            name: cfg.fetch('name'),
            label: cfg['label'],
            starts_at: cfg.fetch('starts_at'),
            ends_at: cfg.fetch('ends_at')
          )
          discount = cfg.fetch('discount_percent', 10).to_i
          candidates.each do |row|
            discounted = ((row[:price].to_i * (100 - discount)) / 100.0 / 1000.0).round * 1000
            discounted = [discounted, 1000].max
            schedule.menu_schedule_items.create!(product: row[:product], price: discounted)
          end
          [schedule]
        end

        def seed_rate_plans(products)
          return [] unless @modules['timed_billing'] == true

          cfg = @definition['rate_plan']
          return [] if cfg.blank?

          service_row = products.find { |row| row[:service] } || products.first
          return [] unless service_row

          plan = RatePlan.new(
            store: @store,
            branch: @branch,
            variant: service_row[:product].default_variant,
            name: cfg.fetch('name'),
            resource_type_code: cfg.fetch('resource_type_code', 'billiard'),
            block_minutes: cfg.fetch('block_minutes', 15),
            grace_minutes: cfg.fetch('grace_minutes', 5),
            minimum_minutes: cfg.fetch('minimum_minutes', 30),
            status: 'active',
            packages: []
          )
          {
            'weekday' => cfg.fetch('weekday_price', 70_000),
            'weekend' => cfg.fetch('weekend_price', 90_000),
            'holiday' => cfg.fetch('holiday_price', 100_000)
          }.each_with_index do |(day_type, price), index|
            plan.rate_rules.build(
              day_type: day_type,
              start_minute: 0,
              end_minute: RateRule::DAY_MINUTES,
              price_per_hour: price,
              label: 'Cả ngày',
              position: index
            )
          end
          plan.save!
          [plan]
        end

        def seed_customers
          SAMPLE_CUSTOMERS.filter_map do |entry|
            CustomerProfile.find_by(store_id: @store.id, phone: entry[:phone]) ||
              CustomerProfile.create!(store: @store, created_by: @actor, name: entry[:name], phone: entry[:phone])
          end
        end

        def ensure_payment_method
          existing = Spree::PaymentMethod.where(store_id: @store.id, active: true, deleted_at: nil)
                                         .find { |pm| pm.type.to_s.include?('Check') }
          return existing if existing

          Spree::PaymentMethod::Check.create!(
            store: @store,
            name: 'Tiền mặt / Chuyển khoản POS',
            active: true,
            display_on: 'both'
          )
        end

        def seed_orders(products, customers, resources)
          sellable = products.reject { |row| row[:service] }
          return 0 if sellable.empty?

          payment_method = ensure_payment_method
          now = Time.current
          shift = Shift.create!(
            store: @store,
            branch: @branch,
            register: @register,
            owner: @actor,
            currency: @currency,
            opening_float: 1_000_000,
            status: 'closed',
            opened_at: now - 2.hours,
            closed_at: now - 30.minutes
          )

          order_specs = [
            { offset: 95.minutes, kind: 'cash', customer: customers[0], count: 2, resource: resources[0] },
            { offset: 65.minutes, kind: 'bank_manual', customer: customers[1], count: 3, resource: resources[1] },
            { offset: 40.minutes, kind: 'cash', customer: nil, count: 2, resource: nil }
          ]

          order_specs.each_with_index do |spec, idx|
            placed_at = now - spec[:offset]
            picked = Array.new(spec[:count]) { |i| sellable[(idx + i) % sellable.size] }.uniq { |r| r[:product].id }
            quantities = picked.each_with_index.map { |row, i| [row, i.zero? ? 2 : 1] }
            total = quantities.sum { |row, qty| row[:price].to_d * qty }
            total_qty = quantities.sum { |_, qty| qty }

            order = Spree::Order.create!(
              store: @store,
              channel: @channel,
              currency: @currency,
              locale: @store.default_locale.presence || 'vi',
              market: @store.default_market,
              status: 'draft',
              item_total: total,
              total: total,
              payment_total: 0,
              total_quantity: total_qty,
              created_by_id: @actor.id,
              preferred_stock_location_id: @branch.stock_location_id
            )

            quantities.each do |row, qty|
              order.line_items.create!(
                variant: row[:product].default_variant,
                quantity: qty,
                price: row[:price],
                currency: @currency
              )
            end

            payment = order.payments.create!(
              payment_method: payment_method,
              amount: total,
              status: 'completed'
            )

            order.update_columns(
              status: 'placed',
              payment_status: 'paid',
              fulfillment_status: 'fulfilled',
              item_total: total,
              total: total,
              payment_total: total,
              total_quantity: total_qty,
              completed_at: placed_at,
              updated_at: placed_at
            )

            use_resource = spec[:resource] && tables_or_resources?
            workspace = Workspace.create!(
              store: @store,
              branch: @branch,
              register: @register,
              shift: shift,
              order: order,
              pos_customer: spec[:customer],
              operational_status: 'completed',
              order_source: 'counter',
              service_mode: use_resource ? 'dine_in' : 'counter',
              resource: use_resource ? spec[:resource] : nil,
              guest_count: use_resource ? 2 : nil
            )

            funds = ReceivedFunds.create!(
              store: @store,
              workspace: workspace,
              branch: @branch,
              register: @register,
              shift: shift,
              actor: @actor,
              kind: spec[:kind],
              status: 'received',
              custody: 'drawer',
              handed_amount: total,
              applied_amount: total,
              change_amount: 0,
              received_net: total,
              currency: @currency,
              reference: spec[:kind] == 'bank_manual' ? "SAMPLE-FT-#{idx + 1}" : nil,
              received_at: placed_at
            )

            FundsAllocation.create!(
              store: @store,
              received_funds: funds,
              workspace: workspace,
              order: order,
              payment: payment,
              status: 'active',
              amount: total,
              currency: @currency
            )

            next unless spec[:kind] == 'cash'

            CashMovement.create!(
              store: @store,
              branch: @branch,
              register: @register,
              shift: shift,
              received_funds: funds,
              source_type: 'Spree::Pos::ReceivedFunds',
              source_id: funds.id,
              actor: @actor,
              kind: 'receipt',
              amount: total,
              currency: @currency
            )
          end

          order_specs.size
        end
      end
    end
  end
end
