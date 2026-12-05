# encoding: UTF-8
require 'sketchup.rb'
require 'extensions.rb'

module ModulV999
  unless file_loaded?(__FILE__)
    ex = SketchupExtension.new('WOODLAB v9.9.9', 'modul_v999/boot')
    ex.description = 'Параметрические нижние и верхние кухонные модули: 3D-превью, список деталей, заготовки'
    ex.version = '9.9.9'
    ex.creator = 'WOODLAB'
    Sketchup.register_extension(ex, true)
    file_loaded(__FILE__)
  end
end
