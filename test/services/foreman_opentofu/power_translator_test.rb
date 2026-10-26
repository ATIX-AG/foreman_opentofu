require 'test_plugin_helper'

module ForemanOpentofu
  class PowerTranslatorTest < ActiveSupport::TestCase
    setup do
      provider_type = ForemanOpentofu::ProviderType.new(:test)
      provider_type.power_control(
        attribute: 'desired_status',
        server: 'test_server',
        values: { on: 'active', off: 'inactive' }
      )

      @translator = ForemanOpentofu::PowerTranslator.new(provider_type)
    end

    test 'maps power actions to provider values' do
      assert_equal 'active', @translator.action_value(:on)
      assert_equal 'inactive', @translator.action_value(:off)
    end

    test 'raises for an unsupported power action' do
      error = assert_raises(ArgumentError) do
        @translator.desired_status('power_state' => 'reboot')
      end

      assert_match 'reboot', error.message
    end

    test 'translates provider statuses to power states' do
      assert_equal :on, @translator.power_state('ACTIVE')
      assert_equal :off, @translator.power_state('inactive')
      assert_equal :unknown, @translator.power_state('pending')
      assert_equal :unknown, @translator.power_state(nil)
    end

    test 'allows a power-only update to the configured server type' do
      resource = {
        'address' => 'test_server.vm1',
        'mode' => 'managed',
        'change' => {
          'actions' => ['update'],
          'before' => { 'desired_status' => 'inactive', 'name' => 'vm1' },
          'after' => { 'desired_status' => 'active', 'name' => 'vm1' },
          'after_unknown' => {},
        },
      }

      assert @translator.power_change_allowed?(resource)
    end

    test 'rejects an update to an unrelated resource' do
      resource = {
        'address' => 'test_volume.vm1',
        'mode' => 'managed',
        'change' => { 'actions' => ['update'], 'before' => {}, 'after' => {} },
      }

      assert_not @translator.power_change_allowed?(resource)
    end

    test 'rejects power updates when no server type is configured' do
      provider_type = ForemanOpentofu::ProviderType.new(:unconfigured)
      translator = ForemanOpentofu::PowerTranslator.new(provider_type)

      resource = {
        'address' => 'anything.vm1',
        'mode' => 'managed',
        'change' => { 'actions' => ['update'], 'before' => {}, 'after' => {} },
      }

      assert_not translator.power_change_allowed?(resource)
    end
  end
end
