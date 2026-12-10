# frozen_string_literal: true

module ::DiscourseSageReputation
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscourseSageReputation
  end
end
