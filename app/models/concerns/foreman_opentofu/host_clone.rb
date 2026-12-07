module ForemanOpentofu
  module HostClone
    def clone
      host = super
      return host unless compute_resource.is_a?(ForemanOpentofu::Tofu)
      return host if host.compute_attributes.blank?

      attrs = host.compute_attributes.deep_dup.with_indifferent_access
      attrs.except!('id', 'identity')
      %w[volumes_attributes volumes].each do |key|
        rename_cloned_volumes(attrs[key])
      end
      host.compute_attributes = attrs
      host
    end

    private

    def rename_cloned_volumes(volumes)
      volumes = volumes.values if volumes.is_a?(Hash)
      Array(volumes).each do |volume|
        next unless volume.is_a?(Hash)

        base = volume['name'].presence || 'volume'
        volume['name'] = "#{base.to_s.first(27)}-#{Foreman.uuid.first(8)}"
      end
    end
  end
end
