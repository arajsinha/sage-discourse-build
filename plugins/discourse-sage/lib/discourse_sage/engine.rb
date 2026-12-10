# frozen_string_literal: true
module ::DiscourseSage
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace DiscourseSage
    config.autoload_paths << File.join(config.root, "lib")
  end
end
