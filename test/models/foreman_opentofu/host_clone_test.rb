require 'test_plugin_helper'

class OpentofuHostCloneTest < ActiveSupport::TestCase
  class Host
    attr_accessor :compute_resource, :compute_attributes

    def clone
      dup
    end

    prepend ForemanOpentofu::HostClone
  end

  %w[string symbol].each do |key_type|
    test "cloning removes #{key_type} VM identifiers while preserving source and resource identifiers" do
      host = Host.new
      host.compute_resource = FactoryBot.build(:opentofu_stackit_cr)
      attrs = {
        'id' => 'source-id',
        'identity' => 'source-identity',
        'image_id' => 'image-id',
        'volumes_attributes' => { '0' => { 'id' => 'volume-id' } },
      }
      attrs = attrs.deep_symbolize_keys if key_type == 'symbol'
      host.compute_attributes = attrs.deep_dup

      cloned_attrs = host.clone.compute_attributes

      assert_not cloned_attrs.key?('id')
      assert_not cloned_attrs.key?('identity')
      assert_equal 'image-id', cloned_attrs['image_id']
      assert_equal 'volume-id', cloned_attrs['volumes_attributes']['0']['id']
      assert_not ForemanOpentofu::ComputeVM.new(host.compute_resource, cloned_attrs).persisted?
      assert_equal attrs, host.compute_attributes
      assert ForemanOpentofu::ComputeVM.new(host.compute_resource, host.compute_attributes).persisted?
    end
  end

  test 'cloning generates distinct volume names without changing the source configuration' do
    host = Host.new
    host.compute_resource = FactoryBot.build(:opentofu_stackit_cr)
    host.compute_attributes = {
      volumes_attributes: { '0' => { name: 'data', size: 20 } },
    }

    first = host.clone.compute_attributes['volumes_attributes']['0']
    second = host.clone.compute_attributes['volumes_attributes']['0']

    assert_match(/\Adata-/, first['name'])
    assert_not_equal first['name'], second['name']
    assert_equal 20, first['size']
    assert_equal 'data', host.compute_attributes[:volumes_attributes]['0'][:name]
  end

  test 'cloning supports volume arrays and bounds generated names' do
    host = Host.new
    host.compute_resource = FactoryBot.build(:opentofu_stackit_cr)
    host.compute_attributes = { 'volumes' => [{ 'name' => 'a' * 100 }, {}] }

    volumes = host.clone.compute_attributes['volumes']

    assert_equal 36, volumes.first['name'].length
    assert_match(/\Avolume-/, volumes.last['name'])
    assert_not_equal volumes.first['name'], volumes.last['name']
  end

  test 'cloning other compute providers preserves volume names' do
    host = Host.new
    host.compute_attributes = { 'volumes' => [{ 'name' => 'data' }] }

    assert_equal host.compute_attributes, host.clone.compute_attributes
  end
end
