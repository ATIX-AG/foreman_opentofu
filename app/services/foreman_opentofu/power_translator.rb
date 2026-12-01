module ForemanOpentofu
  class PowerTranslator
    def initialize(input)
      @provider_type =
        if input.is_a?(ProviderType)
          input
        else
          provider_key = input.name if input.respond_to?(:name)
          provider_key ||= :default
          ProviderTypeManager.find(provider_key) || ProviderType.new(:default)
        end
    end

    def attribute_name
      mapping[:attribute]
    end

    def action_value(action)
      mapping[:values][action.to_sym]
    end

    def power_state(current_raw_status)
      return :unknown if current_raw_status.blank?
      val = current_raw_status.to_s.downcase
      values = mapping[:values]

      if values[:on].casecmp?(val) then :on
      elsif values[:off].casecmp?(val) then :off
      else
        :unknown
      end
    end

    def power_change_allowed?(resource)
      change = resource.fetch('change', {})
      return true if harmless_power_change?(resource, change)

      return false unless valid_power_update_target?(resource, change)

      compare_plan_changes?(change)
    end

    def harmless_power_change?(resource, change)
      change['actions'] == ['no-op'] || resource['mode'] == 'data'
    end

    def desired_status(attributes)
      power_state_key = (attributes['power_state'] || attributes[:power_state]).presence || :on
      action = power_state_key.to_s.downcase.to_sym

      mapping[:values].fetch(action) do
        raise ArgumentError, "Unsupported power action: #{power_state_key.inspect}"
      end
    end

    def mapping
      @provider_type.power_mapping
    end

    def disallowed_states
      @provider_type.disallowed_states
    end

    private

    def valid_power_update_target?(resource, change)
      server_type = mapping[:server].to_s
      address = resource['address'].to_s

      return false if server_type.blank?

      address.split('.').first == server_type && change.fetch('actions', []) == ['update']
    end

    def compare_plan_changes?(change)
      before = change.fetch('before', {}) || {}
      after = change.fetch('after', {}) || {}
      after_unknown = change.fetch('after_unknown', {}) || {}

      compare_plans_allowed?(before, after, after_unknown, attribute_name.to_s)
    end

    def compare_plans_allowed?(before, after, after_unknown, exclude_attr, metadata_context: false)
      keys = (before.keys + after.keys + after_unknown.keys).uniq
      plan = { before: before, after: after, after_unknown: after_unknown }

      keys.all? do |key|
        plan_key_allowed?(key, plan, exclude_attr, metadata_context: metadata_context)
      end
    end

    def plan_key_allowed?(key, plan, exclude_attr, metadata_context:)
      return true if key == exclude_attr

      before = plan[:before]
      after = plan[:after]
      after_unknown = plan[:after_unknown]

      approved_metadata =
        metadata_context || @provider_type.computed_metadata_keys.include?(key)

      unknown = after_unknown[key]
      return approved_metadata if unknown == true

      before_value = before[key]
      after_value = after[key]

      if [before_value, after_value, unknown].any?(Hash)
        compare_plans_allowed?(
          before_value.to_h,
          after_value.to_h,
          unknown.to_h,
          exclude_attr,
          metadata_context: approved_metadata
        )
      else
        before_value == after_value
      end
    end

    def unknown_value_allowed?(key)
      @provider_type.computed_metadata_keys.include?(key)
    end
  end
end
