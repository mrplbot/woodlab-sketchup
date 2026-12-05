# encoding: UTF-8
require 'fileutils'
require 'sketchup.rb'
require 'json'
require 'base64'
require 'digest'
require_relative 'parts'
require_relative 'worktop'
require_relative 'template'

module ModulV999
  # словарь атрибутов оставлен от 6.6: так модули, построенные в 6.6, остаются редактируемыми, а заготовки не теряются
  ATTR = 'ModulV66'
  WT_ATTR = 'ModulV66Worktop' # постоянное имя: столешницы переживают смену версии

  # значение атрибута: сначала постоянное имя, затем метки прошлых версий (ModulV9xxWorktop / ModulV9xxPart)
  def self.attr_any(e, base, suffix, key)
    v = e.get_attribute(base, key)
    return v unless v.nil?
    dicts = e.attribute_dictionaries
    return nil unless dicts
    dicts.each do |d|
      next unless d.name =~ /\AModulV\d+#{suffix}\z/
      v = d[key]
      return v unless v.nil?
    end
    nil
  end

  # язык интерфейса: сохранённый выбор, иначе язык SketchUp
  def self.lang
    @lang ||= begin
      v = Sketchup.read_default(ATTR, 'lang', '')
      v = (Sketchup.get_locale.to_s =~ /\Aru/i ? 'ru' : 'en') if v.to_s.empty?
      v == 'en' ? 'en' : 'ru'
    rescue StandardError
      'ru'
    end
  end

  def self.set_lang(v)
    @lang = v == 'en' ? 'en' : 'ru'
    Sketchup.write_default(ATTR, 'lang', @lang)
  end

  def self.tl(ru, en)
    lang == 'en' ? en : ru
  end

  # ---------- построение в модели ----------
  def self.add_box(parent, name, x, y, z, dx, dy, dz)
    defn = Sketchup.active_model.definitions.add(name)
    face = defn.entities.add_face(
      [0, 0, 0], [dx.mm, 0, 0], [dx.mm, dy.mm, 0], [0, dy.mm, 0]
    )
    face.reverse! if face.normal.z < 0
    face.pushpull(dz.mm)
    inst = parent.entities.add_instance(defn, Geom::Transformation.new([x.mm, y.mm, z.mm]))
    inst.name = name
    inst
  end

  # призма по контуру (пятиугольные детали угла 45°)
  def self.add_poly(parent, name, pts, z, dz)
    defn = Sketchup.active_model.definitions.add(name)
    face = defn.entities.add_face(pts.map { |x, y| [x.mm, y.mm, 0] })
    face.reverse! if face.normal.z < 0
    face.pushpull(dz.mm)
    inst = parent.entities.add_instance(defn, Geom::Transformation.new([0, 0, z.mm]))
    inst.name = name
    inst
  end

  # поворот детали вокруг вертикальной оси (диагональная дверь)
  def self.rotate_part(inst, rot)
    return inst unless rot
    pivot = Geom::Point3d.new(rot['px'].to_f.mm, rot['py'].to_f.mm, 0)
    inst.transformation = Geom::Transformation.rotation(pivot, Z_AXIS, rot['ang'].to_f.degrees) * inst.transformation
    inst
  end

  def self.add_cyl(parent, name, cx, cy, d, h)
    defn = Sketchup.active_model.definitions.add(name)
    circle = defn.entities.add_circle([0, 0, 0], Z_AXIS, (d / 2.0).mm, 24)
    face = defn.entities.add_face(circle)
    face.reverse! if face.normal.z < 0
    face.pushpull(h.mm)
    inst = parent.entities.add_instance(defn, Geom::Transformation.new([cx.mm, cy.mm, 0]))
    inst.name = name
    inst
  end

  def self.hex_rgb(hex)
    hex = hex.to_s.delete('#')
    hex = '888888' unless hex.size == 6
    [hex[0, 2].hex, hex[2, 2].hex, hex[4, 2].hex]
  end

  # имена материала: [русское, английское, цвет]
  def self.material_names(p, key)
    chosen =
      case key
      when 'carcass' then p['m_carcass']
      when 'facade' then p['m_facade']
      when 'hdf' then p['m_hdf']
      end.to_s
    return [chosen, chosen, nil] unless chosen.empty?
    case key
    when 'carcass' then pk = p['c_carcass']; pk = 'stone' unless PALETTE.key?(pk); [PALETTE[pk][0], PALETTE_EN[pk], PALETTE[pk][1]]
    when 'facade' then pk = p['c_facade']; pk = 'slate' unless PALETTE.key?(pk); [PALETTE[pk][0], PALETTE_EN[pk], PALETTE[pk][1]]
    when 'hdf' then ['ДВП', 'HDF', '#e6d8bd']
    else ['Металл (фурнитура)', 'Metal (hardware)', '#a9b0b8']
    end
  end

  # материал детали: выбранный в окне из материалов модели (его же использует OpenCutList)
  # или цвет из палитры, который становится материалом модели с именем цвета. Материал с русским
  # или английским именем уже есть в модели, он берётся повторно, дублей нет
  def self.pick_material(model, p, key)
    ru, en, hex = material_names(p, key)
    found = model.materials[ru] || model.materials[en]
    return found if found
    m = model.materials.add(p['lang'] == 'en' ? en : ru)
    r, g, b = hex_rgb(hex || '#888888')
    m.color = Sketchup::Color.new(r, g, b)
    m
  end

  def self.model_materials
    Sketchup.active_model.materials.map do |mt|
      c = mt.color
      { 'name' => mt.name, 'hex' => format('#%02x%02x%02x', c.red, c.green, c.blue) }
    end
  rescue StandardError
    []
  end

  # ---------- имена модулей ----------
  MODULE_NAMES = {
    'base' => ['Нижний модуль', 'Base cabinet'], 'sink' => ['Модуль под мойку', 'Sink cabinet'],
    'oven' => ['Модуль под духовку', 'Oven cabinet'], 'dw' => ['Ниша под посудомойку', 'Dishwasher niche'],
    'tall' => ['Пенал', 'Tall cabinet'], 'upper' => ['Верхний модуль', 'Upper cabinet']
  }

  CORNER_NAMES = { 'lower' => ['Угловой нижний модуль', 'Corner base cabinet'], 'upper' => ['Угловой верхний модуль', 'Corner upper cabinet'] }

  SHAPE_NAMES = {
    'l90' => { 'lower' => ['Угловой нижний 90°', 'Corner base 90°'], 'upper' => ['Угловой верхний 90°', 'Corner upper 90°'] },
    'd45' => { 'lower' => ['Угловой нижний 45°', 'Corner base 45°'], 'upper' => ['Угловой верхний 45°', 'Corner upper 45°'] }
  }

  def self.module_label(p)
    sh = corner_shape(p)
    return SHAPE_NAMES[sh][p['kind'] == 'upper' ? 'upper' : 'lower'][p['lang'] == 'en' ? 1 : 0] if sh != 'rect'
    if p['corner'].to_s != 'none' && !p['corner'].to_s.empty? && p['mtype'] == 'base'
      return CORNER_NAMES[p['kind'] == 'upper' ? 'upper' : 'lower'][p['lang'] == 'en' ? 1 : 0]
    end
    key = p['kind'] == 'upper' ? 'upper' : p['mtype']
    MODULE_NAMES[key][p['lang'] == 'en' ? 1 : 0]
  end

  def self.auto_names
    MODULE_NAMES.values.flatten + CORNER_NAMES.values.flatten + SHAPE_NAMES.values.flat_map(&:values).flatten
  end

  # ---------- построение и обновление ----------
  def self.fill_group(model, group, p, res)
    mats = {}
    @skipped = []
    res['parts'].each do |q|
      begin
        inst =
          if q['kind'] == 'leg' && q['dx'].to_f > 0.5 && q['dz'].to_f > 0.5
            add_cyl(group, q['name'], q['x'] + q['dx'] / 2.0, q['y'] + q['dy'] / 2.0, q['dx'], q['dz'])
          elsif q['pts']
            add_poly(group, q['name'], q['pts'], q['z'], q['dz'])
          else
            if q['dx'].to_f < 0.1 || q['dy'].to_f < 0.1 || q['dz'].to_f < 0.1
              raise "size #{q['dx']}x#{q['dy']}x#{q['dz']}"
            end
            rotate_part(add_box(group, q['name'], q['x'], q['y'], q['z'], q['dx'], q['dy'], q['dz']), q['rot'])
          end
        mats[q['mat']] ||= pick_material(model, p, q['mat'])
        inst.material = mats[q['mat']] if inst
      rescue StandardError => e
        @skipped << "#{q['name']} (#{e.message})"
      end
    end
  end

  # подпись геометрии: по ней узнаём, правили ли модуль руками
  def self.signature(group)
    insts = group.entities.grep(Sketchup::ComponentInstance)
    items = insts.map do |i|
      o = i.transformation.origin
      b = i.definition.bounds
      [i.name, o.x.to_mm.round(1), o.y.to_mm.round(1), o.z.to_mm.round(1),
       b.width.to_mm.round(1), b.height.to_mm.round(1), b.depth.to_mm.round(1)].join('|')
    end
    other = group.entities.size - insts.size
    Digest::MD5.hexdigest((items.sort + ["other:#{other}"]).join(';'))
  end

  def self.store_attrs(group, p)
    group.set_attribute(ATTR, 'params', JSON.generate(p))
    group.set_attribute(ATTR, 'sig', signature(group))
    group.set_attribute(ATTR, 'ver', '9.9.9')
  end

  WALL_GAP = 60.0

  # размещение нового модуля: вдоль зелёной оси (Y), задней стенкой в 60 мм от неё (плоскость X = 0),
  # фасадом к +X; каждый следующий модуль того же вида ставится вплотную к предыдущему
  def self.placement(model, p)
    kind = p['kind'] == 'upper' ? 'upper' : 'lower'
    edge = 0.0
    all_modules(model).each do |g|
      gp = params_of(g)
      next unless gp && (gp['kind'] == 'upper' ? 'upper' : 'lower') == kind
      bb = g.bounds
      next unless bb.min.x.to_mm > WALL_GAP - 15 && bb.min.x.to_mm < WALL_GAP + 5
      edge = [edge, bb.max.y.to_mm].max
    end
    # поворот на +90° вокруг Z: ширина модуля идёт по +Y, фасад смотрит на +X
    Geom::Transformation.new([(WALL_GAP + footprint_depth(p)).mm, edge.mm, 0]) * Geom::Transformation.rotation(ORIGIN, Z_AXIS, 90.degrees)
  end

  def self.build(p)
    res = analyze(p)
    unless res['errors'].empty?
      UI.messagebox(res['errors'].join("\n"))
      return false
    end
    model = Sketchup.active_model
    model.start_operation(tl('Модуль', 'Cabinet'), true)
    group = model.entities.add_group
    group.name = module_label(p)
    fill_group(model, group, p, res)
    store_attrs(group, p)
    group.transformation = placement(model, p)
    model.commit_operation
    model.selection.clear
    model.selection.add(group)
    if @skipped && !@skipped.empty? && @dlg
      @dlg.execute_script("showFatal(#{(tl('Не созданы детали: ', 'Parts not created: ') + @skipped.first(4).join('; ')).to_json})")
    end
    true
  end

  # ---------- создание модуля «в руке»: рамка модуля на курсоре за верхний задний угол, по клику строится ----------
  class PlaceTool
    def initialize(model, res, on_place, on_end)
      @model = model; @on_place = on_place; @on_end = on_end
      @ip = Sketchup::InputPoint.new
      @ang = 0.0; @right = false; @done = false
      @edges = []
      x0 = y0 = z0 = 1.0e9
      x1 = y1 = z1 = -1.0e9
      res['parts'].each do |q|
        begin
          if q['pts'] && !q['pts'].empty?
            xs = q['pts'].map { |pt| pt.respond_to?(:key?) ? pt['x'] : pt[0] }
            ys = q['pts'].map { |pt| pt.respond_to?(:key?) ? pt['y'] : pt[1] }
            ax, bx, ay, by = xs.min.to_f, xs.max.to_f, ys.min.to_f, ys.max.to_f
          else
            ax = q['x'].to_f; bx = ax + q['dx'].to_f; ay = q['y'].to_f; by = ay + q['dy'].to_f
          end
          az = q['z'].to_f; bz = az + q['dz'].to_f
          next if bx - ax < 0.1 || by - ay < 0.1 || bz - az < 0.1
          x0 = [x0, ax].min; x1 = [x1, bx].max; y0 = [y0, ay].min; y1 = [y1, by].max; z0 = [z0, az].min; z1 = [z1, bz].max
          c = [[ax, ay, az], [bx, ay, az], [bx, by, az], [ax, by, az], [ax, ay, bz], [bx, ay, bz], [bx, by, bz], [ax, by, bz]]
          [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]].each do |i, j|
            @edges << c[i] << c[j]
          end
        rescue StandardError
          next
        end
      end
      @bb = [x0, x1, y0, y1, z0, z1]
    end

    def anchor
      [@right ? @bb[1] : @bb[0], @bb[3], @bb[5]]
    end

    def xf(pt)
      ax, ay, az = anchor
      Geom::Transformation.new(pt) * Geom::Transformation.rotation(Geom::Point3d.new(0, 0, 0), Geom::Vector3d.new(0, 0, 1), @ang) * Geom::Transformation.new(Geom::Vector3d.new(-ax.mm, -ay.mm, -az.mm))
    end

    def hint
      Sketchup.status_text = ModulV999.tl('Левая кнопка — установить · Tab — другой угол · стрелки — повернуть · Esc — отмена', 'Click to place · Tab: other corner · arrows: rotate · Esc: cancel')
    end

    def activate
      @pt = Geom::Point3d.new(0, 0, 0)
      hint
      @model.active_view.invalidate
    end

    def onMouseMove(_flags, x, y, view)
      @ip.pick(view, x, y)
      @pt = @ip.position
      view.tooltip = @ip.tooltip
      view.invalidate
    end

    def onLButtonDown(_flags, x, y, view)
      return if @done
      @ip.pick(view, x, y)
      @pt = @ip.position
      @done = true
      ok = false
      begin
        ok = @on_place.call(@pt, @ang, @right)
      ensure
        begin
          @model.select_tool(nil)
        rescue StandardError
          nil
        end
        @on_end.call(ok)
      end
    end

    def onKeyDown(key, _rpt, _flags, view)
      kl = defined?(VK_LEFT) ? VK_LEFT : 37
      kr = defined?(VK_RIGHT) ? VK_RIGHT : 39
      ku = defined?(VK_UP) ? VK_UP : 38
      kd = defined?(VK_DOWN) ? VK_DOWN : 40
      if key == 9 || key == 84
        @right = !@right
      elsif key == kr || key == ku
        @ang += 90.degrees
      elsif key == kl || key == kd
        @ang -= 90.degrees
      else
        return
      end
      view.invalidate
    end

    def onCancel(_reason, _view)
      cancel
    end

    def deactivate(view)
      cancel unless @done
      view.invalidate
    end

    def getExtents
      bb = Geom::BoundingBox.new
      return bb if @pt.nil? || @bb[0] > @bb[1]
      t = xf(@pt)
      [@bb[0], @bb[1]].each do |x|
        [@bb[2], @bb[3]].each do |y|
          [@bb[4], @bb[5]].each do |z|
            bb.add(Geom::Point3d.new(x.mm, y.mm, z.mm).transform(t))
          end
        end
      end
      bb.add(@pt)
      bb
    end

    def draw(view)
      @ip.draw(view)
      return if @edges.empty? || @pt.nil?
      t = xf(@pt)
      begin
        if @bb[0] <= @bb[1]
          x0, x1, y0, y1, z0, z1 = @bb.map { |v| v.to_f }
          c = [[x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0], [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1]].map { |q| Geom::Point3d.new(q[0].mm, q[1].mm, q[2].mm).transform(t) }
          quads = []
          [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]].each { |f| f.each { |i| quads << c[i] } }
          view.drawing_color = Sketchup::Color.new(63, 150, 98, 70)
          view.draw(GL_QUADS, quads)
          view.line_width = 1
          view.line_stipple = '-'
          view.drawing_color = Sketchup::Color.new(30, 90, 55)
          lines = []
          [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]].each { |i, j| lines << c[i] << c[j] }
          view.draw_lines(lines)
          view.line_stipple = ''
        end
      rescue StandardError
        nil
      end
      pts = @edges.map { |e| Geom::Point3d.new(e[0].mm, e[1].mm, e[2].mm).transform(t) }
      view.line_width = 3
      view.line_stipple = ''
      view.drawing_color = Sketchup::Color.new(20, 110, 60)
      view.draw_lines(pts)
      ax, ay, az = anchor
      p0 = Geom::Point3d.new(ax.mm, ay.mm, az.mm).transform(t)
      view.draw_points([p0], 14, 2, Sketchup::Color.new(240, 110, 20))
    end

    def cancel
      return if @done
      @done = true
      begin
        @model.select_tool(nil)
      rescue StandardError
        nil
      end
      @on_end.call(false)
    end
  end

  def self.place_begin(p)
    return if @place_tool
    res = analyze(p)
    unless res['errors'].empty?
      UI.messagebox(res['errors'].join("\n"))
      return
    end
    model = Sketchup.active_model
    @place_label = module_label(p)
    on_place = lambda do |pt, ang, right|
      begin
        model.start_operation(tl('Модуль', 'Cabinet'), true)
        group = model.entities.add_group
        group.name = module_label(p)
        fill_group(model, group, p, res)
        store_attrs(group, p)
        bb = group.definition.bounds
        ax = right ? bb.max.x : bb.min.x
        group.transformation = Geom::Transformation.new(pt) *
                               Geom::Transformation.rotation(Geom::Point3d.new(0, 0, 0), Geom::Vector3d.new(0, 0, 1), ang) *
                               Geom::Transformation.new(Geom::Vector3d.new(-ax, -bb.max.y, -bb.max.z))
        model.commit_operation
        model.selection.clear
        model.selection.add(group)
        true
      rescue StandardError => e
        begin
          model.abort_operation
        rescue StandardError
          nil
        end
        report_error(e)
        false
      end
    end
    @place_tool = PlaceTool.new(model, res, on_place, ->(ok) { place_finish(ok) })
    model.select_tool(@place_tool)
    begin
      Sketchup.focus
    rescue StandardError
      nil
    end
    if @win && @screen
      @win_full = @win.dup
      sw, sh = @screen
      mw, mh = 330, 150
      @dlg.execute_script("setMini('place')")
      win_anim([mw, mh, ((sw - mw) / 2.0).round, (sh - mh - 40).round]) do
        begin
          @dlg.set_size(mw, mh)
          @dlg.set_position([((sw - mw) / 2.0).round, (sh - mh - 40).round])
        rescue StandardError
          nil
        end
      end
    end
  end

  def self.place_finish(ok)
    @place_tool = nil
    full = @win_full || @win
    skipped = @skipped
    label = @place_label
    return unless @dlg
    win_anim(full) do
      @win = full
      begin
        @dlg.set_size(full[0], full[1])
        @dlg.set_position([full[2], full[3]])
      rescue StandardError
        nil
      end
      @dlg.execute_script("setMini('off')")
      @dlg.execute_script("showOk(#{(tl('Построен: ', 'Built: ') + label.to_s).to_json})") if ok
      if ok && skipped && !skipped.empty?
        @dlg.execute_script("showFatal(#{(tl('Не созданы детали: ', 'Parts not created: ') + skipped.first(4).join('; ')).to_json})")
      end
    end
  end

  def self.place_cancel
    t = @place_tool
    return false unless t
    t.cancel
    true
  end

  # ---------- мои настройки по умолчанию ----------
  def self.user_defaults_file
    File.join(File.dirname(tpl_file), 'defaults.json')
  end

  def self.user_defaults
    f = user_defaults_file
    return {} unless File.exist?(f)
    h = JSON.parse(File.read(f, encoding: 'UTF-8'))
    h.is_a?(Hash) ? h : {}
  rescue StandardError
    {}
  end

  def self.user_defaults_write(h)
    f = user_defaults_file
    FileUtils.mkdir_p(File.dirname(f))
    File.write(f, JSON.generate(h), encoding: 'UTF-8')
  end

  def self.defaults_for(kind)
    base = kind == 'upper' ? UPPER_DEFAULTS : LOWER_DEFAULTS
    u = user_defaults[kind == 'upper' ? 'upper' : 'lower']
    u.is_a?(Hash) ? base.merge(u) : base
  end

  def self.module_group?(e)
    e.is_a?(Sketchup::Group) && e.valid? && !e.get_attribute(ATTR, 'params').nil?
  end

  # модули в выделении: сам модуль или любая его деталь внутри
  def self.find_modules(sel)
    found = []
    sel.each do |e|
      cur = e
      10.times do
        break if cur.nil?
        if module_group?(cur)
          found << cur unless found.include?(cur)
          break
        end
        par = cur.respond_to?(:parent) ? cur.parent : nil
        cur = par.respond_to?(:instances) ? par.instances.first : nil
      end
    end
    found
  end

  def self.all_modules(model)
    model.entities.select { |e| module_group?(e) }
  end

  def self.params_of(group)
    JSON.parse(group.get_attribute(ATTR, 'params'))
  rescue StandardError
    nil
  end

  def self.manually_changed?(group)
    sig = group.get_attribute(ATTR, 'sig')
    !sig.nil? && sig != signature(group)
  end

  # пересборка модуля на месте: положение и поворот группы сохраняются, рост от левого нижнего угла
  def self.update_group(group, p, ask = true)
    res = analyze(p)
    unless res['errors'].empty?
      UI.messagebox(res['errors'].join("\n"))
      return false
    end
    if ask && manually_changed?(group)
      msg = tl("В модуле «#{group.name}» есть ручные правки. При обновлении они будут потеряны. Продолжить?",
               "Cabinet \"#{group.name}\" has manual changes. They will be lost on update. Continue?")
      return false unless UI.messagebox(msg, MB_YESNO) == IDYES
    end
    model = Sketchup.active_model
    model.start_operation(tl('Обновить модуль', 'Update cabinet'), true)
    group.make_unique if group.respond_to?(:make_unique)
    old_defs = group.entities.grep(Sketchup::ComponentInstance).map(&:definition).uniq
    old_name = group.name
    group.entities.clear!
    fill_group(model, group, p, res)
    old_defs.each do |df|
      begin
        model.definitions.remove(df) if df.valid? && df.instances.empty?
      rescue StandardError
        nil
      end
    end
    group.name = module_label(p) if old_name.to_s.empty? || auto_names.include?(old_name)
    store_attrs(group, p)
    model.commit_operation
    true
  end


  # ---------- столешница ----------
  def self.wt_defaults
    JSON.parse(Sketchup.read_default(WT_ATTR, 'opts', '{}'))
  rescue StandardError
    {}
  end

  # нижние модули под столешницей: выделенные, иначе все; пеналы и верхние не берём
  def self.worktop_modules(model, groups = nil)
    groups ||= find_modules(model.selection)
    groups = all_modules(model) if groups.empty?
    list = []
    groups.each do |g|
      p = params_of(g)
      next unless p && p['kind'] != 'upper' && p['mtype'] != 'tall'
      p = normalize(p)
      tr = g.transformation
      pts = [[0, 0], [p['w'], footprint_depth(p)]].map { |x, y| tr * Geom::Point3d.new(x.mm, y.mm, 0) }
      fv = tr.yaxis
      fv = Geom::Vector3d.new(-fv.x, -fv.y, 0)
      next if fv.length < 0.5
      if fv.x.abs > fv.y.abs
        fx = fv.x > 0 ? 1 : -1; fy = 0
      else
        fx = 0; fy = fv.y > 0 ? 1 : -1
      end
      xs = pts.map { |q| q.x.to_mm }; ys = pts.map { |q| q.y.to_mm }
      list << { 'x0' => xs.min, 'x1' => xs.max, 'y0' => ys.min, 'y1' => ys.max, 'fx' => fx, 'fy' => fy,
                'd' => p['d'], 'ztop' => g.bounds.max.z.to_mm - 0.0 }
    end
    list
  end

  def self.wt_material(model)
    name = tl('Столешница', 'Worktop')
    m = model.materials[name] || model.materials['Столешница'] || model.materials['Worktop']
    unless m
      m = model.materials.add(name)
      m.color = Sketchup::Color.new(70, 70, 74)
    end
    m
  end

  def self.worktop_groups(model)
    model.entities.select { |e| e.is_a?(Sketchup::Group) && e.valid? && !attr_any(e, WT_ATTR, 'Worktop', 'pieces').nil? }
  end

  def self.worktop_build(o = nil, groups = nil)
    model = Sketchup.active_model
    mods = worktop_modules(model, groups)
    if mods.empty?
      UI.messagebox(tl('Нет нижних модулей для столешницы. Выбери нижние модули, построенные плагином.',
                       'There are no base cabinets for the worktop. Select base cabinets built by the plugin.'))
      return nil
    end
    d = { 'thick' => 38, 'stock' => 0, 'front' => 40, 'rear' => 60, 'ends' => 0 }.merge(wt_defaults)
    o = d.merge(o || {})
    o = { 'thick' => o['thick'].to_f, 'stock' => o['stock'].to_f, 'front' => o['front'].to_f, 'rear' => o['rear'].to_f, 'ends' => o['ends'].to_f }
    o['thick'] = 38.0 if o['thick'] <= 0
    Sketchup.write_default(WT_ATTR, 'opts', JSON.generate(o))
    plan = Worktop.plan(mods, o)
    if plan['pieces'].empty?
      UI.messagebox(tl('Не удалось определить ряды модулей.', 'Could not determine the cabinet runs.'))
      return nil
    end
    existing = worktop_rects(model)
    trim_pieces!(plan['pieces'], existing)
    n_old = worktop_groups(model).size
    model.start_operation(tl('Столешница', 'Worktop'), true)
    mat = wt_material(model)
    group = model.entities.add_group
    group.name = n_old.zero? ? tl('Столешница', 'Worktop') : "#{tl('Столешница', 'Worktop')} #{n_old + 1}"
    plan['pieces'].each_with_index do |pc, i|
      nm = "#{tl('Столешница', 'Worktop')} #{n_old + 1}.#{pc['run']}"
      inst = add_box(group, nm, pc['x0'], pc['y0'], pc['z'], pc['x1'] - pc['x0'], pc['y1'] - pc['y0'], pc['T'])
      inst.material = mat
    end
    group.set_attribute(WT_ATTR, 'pieces', JSON.generate(plan['pieces'].map { |pc| pc.select { |k, _| %w[run no L W T stock x0 x1 y0 y1].include?(k) } }))
    model.commit_operation
    plan
  end

  # прямоугольники уже построенных кусков столешницы (мм, в мире)
  def self.worktop_rects(model)
    out = []
    worktop_groups(model).each do |g|
      JSON.parse(attr_any(g, WT_ATTR, 'Worktop', 'pieces')).each do |pc|
        out << pc if pc['x0'] && pc['x1'] && pc['y0'] && pc['y1']
      end
    end
    out
  rescue StandardError
    []
  end

  # новый кусок упирается встык в уже построенный: укорачиваем его вдоль длинной стороны
  def self.trim_pieces!(pieces, existing)
    pieces.each do |p|
      existing.each do |e|
        ox0 = [p['x0'], e['x0']].max; ox1 = [p['x1'], e['x1']].min
        oy0 = [p['y0'], e['y0']].max; oy1 = [p['y1'], e['y1']].min
        next unless ox1 - ox0 > 1 && oy1 - oy0 > 1
        if (p['x1'] - p['x0']) >= (p['y1'] - p['y0'])
          if ox0 <= p['x0'] + 1 then p['x0'] = ox1 elsif ox1 >= p['x1'] - 1 then p['x1'] = ox0 end
        else
          if oy0 <= p['y0'] + 1 then p['y0'] = oy1 elsif oy1 >= p['y1'] - 1 then p['y1'] = oy0 end
        end
      end
      dx = p['x1'] - p['x0']; dy = p['y1'] - p['y0']
      p['L'] = [dx, dy].max
      p['W'] = [dx, dy].min
    end
  end

  # соседние прямоугольники (касание по стороне)
  def self.touching?(a, b, tol = 1.0, min_ov = 50.0)
    ox = [a['x1'], b['x1']].min - [a['x0'], b['x0']].max
    oy = [a['y1'], b['y1']].min - [a['y0'], b['y0']].max
    (ox.abs <= tol && oy > min_ov) || (oy.abs <= tol && ox > min_ov) || (ox > 0 && oy > 0 && (ox <= 2 * tol + 1 || oy <= 2 * tol + 1))
  end

  # фурнитура по столешнице и стыкам верхних модулей (общая по набору)
  def self.kitchen_extra_spec(groups)
    rows = []
    begin
      rects = worktop_rects(Sketchup.active_model)
      unless rects.empty?
        joints = 0
        rects.each_with_index { |a, i| rects.each_with_index { |b, j| joints += 1 if j > i && touching?(a, b) } }
        plinth = rects.sum { |r| r['L'].to_f } / 1000.0
        free = [2 * rects.size - joints, 0].max
        rows << [tl('Плинтус столешницы, м', 'Worktop skirting, m'), plinth.round(2), tl('по задней стороне кусков, м.п.', 'along the rear side of the pieces, running m')]
        rows << [tl('Торец столешницы алюминиевый, шт', 'Aluminium worktop end cap, pcs'), free, tl('на свободные концы кусков', 'on the free ends of the pieces')]
        rows << [tl('Угловой стык столешницы, шт', 'Worktop corner joint, pcs'), joints, tl('куски встык в углу', 'pieces butt-jointed in the corner')] if joints > 0
      end
    rescue StandardError => e
      puts "worktop spec: #{e.message}"
    end
    begin
      ups = groups.select { |g| (pp = params_of(g)) && pp['kind'] == 'upper' }.map { |g| b = g.bounds; { 'x0' => b.min.x.to_mm, 'x1' => b.max.x.to_mm, 'y0' => b.min.y.to_mm, 'y1' => b.max.y.to_mm, 'z0' => b.min.z.to_mm, 'z1' => b.max.z.to_mm } }
      j = 0
      ups.each_with_index do |a, i|
        ups.each_with_index do |b, k|
          next unless k > i
          oz = [a['z1'], b['z1']].min - [a['z0'], b['z0']].max
          next unless oz > 50
          ox = [a['x1'], b['x1']].min - [a['x0'], b['x0']].max
          oy = [a['y1'], b['y1']].min - [a['y0'], b['y0']].max
          j += 1 if (ox.abs <= 5 && oy > 50) || (oy.abs <= 5 && ox > 50)
        end
      end
      rows << [tl('Стяжка модулей, шт', 'Cabinet connector, pcs'), 2 * j, tl("по 2 на каждый стык верхних модулей (стыков: #{j})", "2 per joint between upper cabinets (joints: #{j})")] if j > 0
    rescue StandardError => e
      puts "upper joints: #{e.message}"
    end
    rows
  end

  def self.worktop_summary(plan)
    lines = plan['pieces'].each_with_index.map do |pc, i|
      tl("Кусок #{i + 1}: #{pc['L'].round} × #{pc['W'].round} × #{pc['T'].round} мм, цельный",
         "Piece #{i + 1}: #{pc['L'].round} × #{pc['W'].round} × #{pc['T'].round} mm, one piece")
    end
    over = plan['pieces'].select { |pc| pc['stock'].to_f > 0 ? pc['L'] > pc['stock'].to_f + 0.5 : pc['L'] > 4000.5 }
    unless over.empty?
      lines << tl('Внимание: кусок длиннее заготовки. Выбери заготовку 4000 мм или сделай два куска (выбери модули двумя частями).',
                  'Warning: a piece is longer than the board. Choose a 4000 mm board or build two pieces (select the cabinets in two parts).')
    end
    lines.join("\n")
  end

  # строки столешницы для общего раскроя
  def self.worktop_rows
    rows = Hash.new(0)
    worktop_groups(Sketchup.active_model).each do |g|
      JSON.parse(attr_any(g, WT_ATTR, 'Worktop', 'pieces')).each { |pc| rows[[pc['L'].round(0), pc['W'].round(0), pc['T'].round(0), pc['stock'].round(0)]] += 1 }
    end
    rows.map { |(l, w, t, st), q| { 'L' => l, 'W' => w, 't' => t, 'stock' => st, 'qty' => q } }
  rescue StandardError
    []
  end


  # ---------- свои детали ----------
  PART_ATTR = 'ModulV66Part'

  def self.read_parts_lib
    JSON.parse(Sketchup.read_default(ATTR, 'parts_lib', '{}'))
  rescue StandardError
    {}
  end

  def self.write_parts_lib(h)
    Sketchup.write_default(ATTR, 'parts_lib', JSON.generate(h))
  end

  def self.part_groups(model)
    model.entities.select { |e| e.is_a?(Sketchup::Group) && e.valid? && !attr_any(e, PART_ATTR, 'Part', 'part').nil? }
  end

  # отдельная деталь в модели: компонент в группе, ставится справа от ряда модулей, qty копий подряд
  def self.build_custom(cp, mname, qty)
    c = clean_custom(cp)
    return nil unless c
    dx, dy, dz = custom_dims(c)
    model = Sketchup.active_model
    model.start_operation(tl('Своя деталь', 'Custom part'), true)
    mat = nil
    unless mname.to_s.empty?
      mat = model.materials[mname.to_s]
    end
    mat ||= pick_material(model, { 'c_carcass' => 'stone', 'c_facade' => 'slate', 'm_carcass' => '', 'm_facade' => '', 'm_hdf' => '' }, c['mat'])
    y_edge = part_groups(model).map { |g| g.bounds.max.y.to_mm }.max || 0.0
    last = nil
    [[qty.to_i, 1].max, 50].min.times do |i|
      g = model.entities.add_group
      g.name = c['name']
      inst = add_box(g, c['name'], 0, 0, 0, dx, dy, dz)
      inst.material = mat
      g.set_attribute(PART_ATTR, 'part', JSON.generate(c.merge('mname' => mname.to_s)))
      g.transformation = Geom::Transformation.new([1500.mm, (y_edge + 100 + i * (dy + 50)).mm, 0])
      last = g
    end
    model.commit_operation
    if last
      model.selection.clear
      model.selection.add(last)
    end
    last
  end

  # детали-одиночки для общего раскроя
  def self.custom_extras(model, only_selected)
    groups = part_groups(model)
    if only_selected
      sel = model.selection.to_a
      groups = groups.select { |g| sel.include?(g) }
    end
    groups.map do |g|
      c = JSON.parse(attr_any(g, PART_ATTR, 'Part', 'part'))
      dx, dy, dz = custom_dims(c)
      { 'name' => c['name'], 'mat' => c['mat'], 'dx' => dx, 'dy' => dy, 'dz' => dz, 'cd' => [c['l'], c['w'], c['t']],
        'edge' => custom_edge(c), 'cut' => true }
    end
  rescue StandardError
    []
  end

  # ---------- общий раскрой ----------
  def self.combine(items, extras = [])
    cut = {}
    spec = {}
    mods = []
    unless extras.empty?
      cut_rows(extras, { 'lang' => lang }).each do |r|
        key = [r['mat'], r['L'].round(1), r['W'].round(1), r['T'].round(1), r['edge'].round(0), r['et']]
        c = (cut[key] ||= r.merge('qty' => 0, 'names' => []))
        c['qty'] += r['qty']
        r['names'].each { |n| c['names'] << n unless c['names'].include?(n) || c['names'].size >= 3 }
      end
      extras.each { |e| mods << { 'name' => e['name'], 'size' => "#{e['cd'][0].round} × #{e['cd'][1].round} × #{e['cd'][2].round}", 'count' => 1 } }
    end
    dtab = {}
    items.each do |p, res, cnt|
      mods << { 'name' => module_label(p), 'size' => "#{p['w'].round} × #{p['h'].round} × #{p['d'].round}", 'count' => cnt }
      res['cut'].each do |r|
        key = [r['mat'], r['L'].round(1), r['W'].round(1), r['T'].round(1), r['edge'].round(0), r['et']]
        c = (cut[key] ||= r.merge('qty' => 0, 'names' => []))
        c['qty'] += r['qty'] * cnt
        r['names'].each { |n| c['names'] << n unless c['names'].include?(n) || c['names'].size >= 3 }
      end
      dd = res['drill']
      if dd && !dd['na'] && dd['table']
        dd['table'].each do |r|
          k = [r['type'], r['d'], r['depth']]
          e = (dtab[k] ||= r.merge('qty' => 0))
          e['qty'] += r['qty'] * cnt
        end
      end
      res['spec'].each do |s|
        e = (spec[s[0]] ||= [s[0], 0, s[2]])
        e[1] += s[1] * cnt
      end
    end
    cuts = cut.values.sort_by { |r| [r['mat'], -r['L']] }
    area = Hash.new(0.0)
    cuts.each { |r| area[r['mat']] += r['L'] * r['W'] * r['qty'] / 1_000_000.0 }
    totals = {
      'parts' => cuts.sum { |r| r['qty'] },
      'carcass_m2' => area['carcass'], 'facade_m2' => area['facade'], 'hdf_m2' => area['hdf'],
      'carcass_sheets' => (area['carcass'] * WASTE / LDSP_SHEET).ceil,
      'facade_sheets' => (area['facade'] * WASTE / LDSP_SHEET).ceil,
      'hdf_sheets' => (area['hdf'] * WASTE / HDF_SHEET).ceil,
      'edge_m' => cuts.sum { |r| r['edge'] * r['qty'] } / 1000.0
    }
    { 'modules' => mods, 'cut' => cuts, 'spec' => spec.values, 'totals' => totals,
      'drill' => (dtab.empty? ? nil : { 'na' => false, 'table' => dtab.values.sort_by { |r| [r['type'], r['d']] } }) }
  end

  # модули для общего списка: выделенные, а если ничего не выделено, то все в модели
  def self.kitchen_result
    model = Sketchup.active_model
    groups = find_modules(model.selection)
    only_sel = !groups.empty?
    groups = all_modules(model) if groups.empty?
    extras = custom_extras(model, only_sel)
    return nil if groups.empty? && extras.empty?
    grouped = {}
    groups.each do |g|
      p = params_of(g)
      next unless p
      p = normalize(p.merge('lang' => lang))
      key = JSON.generate(p)
      grouped[key] ||= [p, analyze(p), 0]
      grouped[key][2] += 1
    end
    items = grouped.values.select { |_p, r, _c| r['errors'].empty? }
    return nil if items.empty? && extras.empty?
    kr = combine(items, extras)
    kr['spec'] = kr['spec'] + kitchen_extra_spec(groups)
    kr.merge('worktop' => worktop_rows, 'count' => groups.size + extras.size, 'scope' => (find_modules(model.selection).empty? ? 'all' : 'selection'))
  end

  # ---------- Деталировка ----------
  def self.dtl_file
    File.join(File.dirname(tpl_file), 'detalirovka.json')
  end

  def self.dtl_settings
    f = dtl_file
    return JSON.parse(File.read(f, encoding: 'UTF-8')) if File.exist?(f)
    {}
  rescue StandardError
    {}
  end

  def self.dtl_settings_write(h)
    f = dtl_file
    FileUtils.mkdir_p(File.dirname(f))
    File.write(f, JSON.generate(h), encoding: 'UTF-8')
  rescue StandardError => e
    puts "dtl save: #{e.message}"
  end

  def self.dtl_result
    k = kitchen_result
    return nil unless k
    model = Sketchup.active_model
    groups = find_modules(model.selection)
    groups = all_modules(model) if groups.empty?
    grouped = {}
    groups.each do |g|
      p = params_of(g)
      next unless p
      p = normalize(p.merge('lang' => lang))
      key = JSON.generate(p)
      grouped[key] ||= [p, analyze(p), 0]
      grouped[key][2] += 1
    end
    mods = grouped.values.select { |_p, r, _c| r['errors'].empty? }.map { |p, r, c| { 'p' => p, 'res' => r, 'count' => c, 'label' => module_label(p) } }
    k.merge('mods' => mods, 'settings' => dtl_settings)
  end

  # ---------- CSV ----------
  def self.csv_cell(v)
    s = v.is_a?(Float) ? format('%.1f', v).tr('.', ',') : v.to_s
    '"' + s.gsub('"', '""') + '"'
  end

  def self.m2s(v)
    format('%.2f', v.to_f).tr('.', ',')
  end

  def self.write_csv(res, mods = nil)
    path = UI.savepanel(tl('Сохранить список деталей', 'Save parts list'), Dir.home, tl('spisok_detaley.csv', 'parts_list.csv'))
    return unless path
    path += '.csv' unless path.downcase.end_with?('.csv')
    lines = []
    if mods
      lines << [tl('Модули', 'Cabinets'), tl('Размер, мм', 'Size, mm'), tl('Кол-во', 'Qty')]
      mods.each { |m| lines << [m['name'], m['size'], m['count']] }
      lines << []
    end
    lines << ['№', tl('Название', 'Name'), tl('Материал', 'Material'), tl('Длина, мм', 'Length, mm'), tl('Ширина, мм', 'Width, mm'),
              tl('Толщина, мм', 'Thickness, mm'), tl('Кол-во', 'Qty'), tl('Кромка на 1 шт, мм', 'Edging per piece, mm')]
    res['cut'].each_with_index do |r, i|
      lines << [i + 1, r['names'].join(', '), r['material'], r['L'].to_f, r['W'].to_f, r['T'].to_f, r['qty'], r['edge'].round(0)]
    end
    lines << []
    lines << [tl('Фурнитура', 'Hardware'), tl('Количество', 'Quantity'), tl('Примечание', 'Note')]
    res['spec'].each { |s| lines << s }
    lines << []
    t = res['totals']
    lines << [tl('Итого деталей', 'Total parts'), t['parts']]
    lines << [tl('ЛДСП корпус, м2', 'Chipboard carcass, m2'), m2s(t['carcass_m2']), tl("листов 2800x2070 с запасом 15%: #{t['carcass_sheets']}", "2800x2070 sheets with 15% waste: #{t['carcass_sheets']}")]
    lines << [tl('Фасады, м2', 'Fronts, m2'), m2s(t['facade_m2']), tl("листов: #{t['facade_sheets']}", "sheets: #{t['facade_sheets']}")]
    lines << [tl('ДВП, м2', 'HDF, m2'), m2s(t['hdf_m2']), tl("листов 2745x1700: #{t['hdf_sheets']}", "2745x1700 sheets: #{t['hdf_sheets']}")]
    lines << [tl('Кромка, м', 'Edging, m'), t['edge_m'].to_f]
    dr = res['drill']
    if dr && !dr['na'] && dr['table'] && !dr['table'].empty?
      lines << []
      lines << [tl('Сверловка (сводка)', 'Drilling (summary)'), 'Ø', tl('Глубина, мм', 'Depth, mm'), tl('Кол-во', 'Qty')]
      dr['table'].each { |r| lines << [r['label'], r['d'].to_f, r['depth'].to_f, r['qty']] }
      if dr['sheets']
        lines << []
        lines << [tl('Деталь', 'Part'), tl('Где', 'Where'), 'X, ' + tl('мм', 'mm'), 'Y, ' + tl('мм', 'mm'), 'Ø', tl('Глубина, мм', 'Depth, mm'), tl('Отверстие', 'Hole'), tl('Шт. деталей', 'Pcs')]
        dr['sheets'].each do |sh|
          sh['holes'].each do |h|
            where = h['where'] == 'face' ? (h['face'] == 'A' ? tl('пласть А', 'face A') : tl('пласть Б', 'face B')) : h['edge_label']
            px = h['u'].to_f; py = h['v'].to_f
            if h['where'] == 'edge'
              px = 0.0 if h['edge'] == 'u0'
              px = sh['L'].to_f if h['edge'] == 'u1'
              py = 0.0 if h['edge'] == 'v0'
              py = sh['W'].to_f if h['edge'] == 'v1'
            end
            lines << [sh['name'], where, px, py, h['d'].to_f, h['thru'] ? tl('сквозное', 'through') : h['depth'].to_f, h['label'], sh['qty']]
          end
        end
      end
    end
    if res['worktop'] && !res['worktop'].empty?
      lines << []
      lines << [tl('Столешница', 'Worktop'), tl('Длина, мм', 'Length, mm'), tl('Глубина, мм', 'Depth, mm'), tl('Толщина, мм', 'Thickness, mm'), tl('Кол-во', 'Qty'), tl('Заготовка, мм', 'Board, mm')]
      res['worktop'].each_with_index { |r, i| lines << [i + 1, r['L'], r['W'], r['t'], r['qty'], r['stock']] }
    end
    File.open(path, 'w:UTF-8') do |f|
      f.write("﻿")
      lines.each { |l| f.puts(l.map { |c| csv_cell(c) }.join(';')) }
    end
    Sketchup.status_text = tl("Список деталей сохранён: #{path}", "Parts list saved: #{path}")
  end

  # ---------- PDF: страницы приходят готовыми JPEG (base64), Ruby собирает из них PDF ----------
  def self.jpeg_size(bin)
    i = 2
    while i < bin.bytesize - 9
      i += 1 while bin.getbyte(i) != 0xFF && i < bin.bytesize - 9
      mk = bin.getbyte(i + 1)
      if mk && mk >= 0xC0 && mk <= 0xCF && ![0xC4, 0xC8, 0xCC].include?(mk)
        h = (bin.getbyte(i + 5) << 8) | bin.getbyte(i + 6)
        w = (bin.getbyte(i + 7) << 8) | bin.getbyte(i + 8)
        return [w, h]
      end
      len = (bin.getbyte(i + 2) << 8) | bin.getbyte(i + 3)
      i += 2 + len
    end
    nil
  end

  def self.build_pdf(jpegs, title = 'WOODLAB')
    objs = []
    n = jpegs.size
    objs << "<< /Type /Catalog /Pages 2 0 R >>".b
    kids = (0...n).map { |i| "#{3 + i * 3} 0 R" }.join(' ')
    objs << "<< /Type /Pages /Kids [#{kids}] /Count #{n} >>".b
    jpegs.each_with_index do |jp, i|
      w, h = jpeg_size(jp) || [1754, 1240]
      pw, ph = w > h ? [841.89, 595.28] : [595.28, 841.89]
      pg = 3 + i * 3
      objs << "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 #{pw} #{ph}] /Resources << /XObject << /Im0 #{pg + 1} 0 R >> >> /Contents #{pg + 2} 0 R >>".b
      objs << ("<< /Type /XObject /Subtype /Image /Width #{w} /Height #{h} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length #{jp.bytesize} >>\nstream\n".b + jp + "\nendstream".b)
      c = "q #{pw} 0 0 #{ph} 0 0 cm /Im0 Do Q"
      objs << "<< /Length #{c.bytesize} >>\nstream\n#{c}\nendstream".b
    end
    out = "%PDF-1.4\n".b
    offs = []
    objs.each_with_index do |o, i|
      offs << out.bytesize
      out << "#{i + 1} 0 obj\n".b << o << "\nendobj\n".b
    end
    xr = out.bytesize
    out << "xref\n0 #{objs.size + 1}\n0000000000 65535 f \n".b
    offs.each { |o| out << format("%010d 00000 n \n", o).b }
    out << "trailer\n<< /Size #{objs.size + 1} /Root 1 0 R >>\nstartxref\n#{xr}\n%%EOF\n".b
    out
  end

  def self.save_pdf(pages, meta)
    jpegs = pages.map { |b| Base64.decode64(b.sub(/\Adata:image\/jpeg;base64,/, '')) }
    return UI.messagebox(tl('Нет страниц для PDF', 'No pages for the PDF')) if jpegs.empty?
    nm = (meta['name'] || 'karta_sverlovki').to_s.gsub(/[^\p{L}\p{N}_\- ]/, '').strip
    nm = 'karta_sverlovki' if nm.empty?
    path = UI.savepanel(tl('Сохранить карту сверловки (PDF)', 'Save drilling map (PDF)'), Dir.home, nm + '.pdf')
    return unless path
    path += '.pdf' unless path.downcase.end_with?('.pdf')
    File.open(path, 'wb') { |f| f.write(build_pdf(jpegs)) }
    Sketchup.status_text = tl("PDF сохранён: #{path}", "PDF saved: #{path}")
  end

  def self.export_csv(p)
    res = analyze(p)
    unless res['errors'].empty?
      UI.messagebox(res['errors'].join("\n"))
      return
    end
    write_csv(res)
  end

  # ---------- заготовки ----------
  def self.read_presets
    JSON.parse(Sketchup.read_default(ATTR, 'presets', '{}'))
  rescue StandardError
    {}
  end

  def self.write_presets(h)
    Sketchup.write_default(ATTR, 'presets', JSON.generate(h))
  end

  # ---------- правка стандарта в отдельной сцене ----------
  def self.std_edit_scene(p, res)
    model = Sketchup.active_model
    std_edit_cleanup
    model.start_operation(tl('Правка стандарта', 'Edit standard'), true)
    tag = model.layers.add('WOODLAB_edit')
    @edit_hidden = model.layers.select { |l| l != tag && l.visible? }
    group = model.entities.add_group
    group.name = module_label(p)
    fill_group(model, group, p, res)
    group.layer = tag
    group.transformation = Geom::Transformation.new([0, -20_000.mm, 0])
    @edit_prev_active = model.active_layer
    model.active_layer = tag
    @edit_hidden.each { |l| l.visible = false rescue nil }
    model.commit_operation
    @edit_group = group
    @edit_hidden_ents = []
    begin
      pg = model.pages.add(tl('WOODLAB: правка стандарта', 'WOODLAB: edit standard'))
      model.pages.selected_page = pg
      @edit_page = pg
    rescue StandardError
      @edit_page = nil
    end
    model.selection.clear
    model.selection.add(group)
    model.active_view.zoom(group)
  end

  class PickObserver < Sketchup::SelectionObserver
    def initialize(&blk)
      super()
      @blk = blk
    end

    def onSelectionBulkChange(sel)
      @blk.call(sel)
    end

    def onSelectionAdded(sel, _e)
      @blk.call(sel)
    end
  end

  # плавное изменение размера и положения окна плагина
  def self.win_anim(to, steps = 14, &done)
    return (done && done.call) unless @dlg && @win
    from = (@win_now || @win).dup
    i = 0
    id = nil
    id = UI.start_timer(0.02, true) do
      i += 1
      u = [i.to_f / steps, 1.0].min
      e = u < 0.5 ? 2 * u * u : 1 - ((-2 * u + 2)**2) / 2
      cur = (0..3).map { |k| (from[k] + (to[k] - from[k]) * e).round }
      begin
        @dlg.set_size(cur[0], cur[1])
        @dlg.set_position([cur[2], cur[3]])
      rescue StandardError
        nil
      end
      @win_now = cur
      if u >= 1.0
        UI.stop_timer(id)
        done.call if done
      end
    end
  end

  def self.pick_stop
    if @pick_obs
      begin
        Sketchup.active_model.selection.remove_observer(@pick_obs)
      rescue StandardError
        nil
      end
      @pick_obs = nil
    end
  end

  def self.pick_start(kind)
    pick_stop
    return unless @win
    @pick_kind = kind
    @pick_result = nil
    model = Sketchup.active_model
    model.selection.clear
    @pick_obs = PickObserver.new do |sel|
      begin
        next if @pick_result || sel.empty?
        t = tpl_capture(sel.to_a, '', @pick_kind)
        next unless t
        @pick_result = t
        pick_stop
        pick_finish(true)
      rescue StandardError
        nil
      end
    end
    model.selection.add_observer(@pick_obs)
    @win_full = @win.dup
    sw, sh = @screen
    mw, mh = 330, 150
    @dlg.execute_script("setMini('wait')")
    win_anim([mw, mh, ((sw - mw) / 2.0).round, (sh - mh - 40).round]) do
      begin
        @dlg.set_size(mw, mh)
        @dlg.set_position([((sw - mw) / 2.0).round, (sh - mh - 40).round])
      rescue StandardError
        nil
      end
    end
  end

  def self.wt_pick_start(o)
    pick_stop
    return unless @win
    @wt_opts = o
    Sketchup.active_model.selection.clear
    @win_full = @win.dup
    sw, sh = @screen
    mw, mh = 330, 150
    @dlg.execute_script("setMini('wt')")
    win_anim([mw, mh, ((sw - mw) / 2.0).round, (sh - mh - 40).round]) do
      begin
        @dlg.set_size(mw, mh)
        @dlg.set_position([((sw - mw) / 2.0).round, (sh - mh - 40).round])
      rescue StandardError
        nil
      end
    end
  end

  def self.wt_pick_done
    groups = find_modules(Sketchup.active_model.selection)
    if groups.empty?
      UI.messagebox(tl('Сначала выбери модули в модели, потом нажми «Готово».', 'Select cabinets in the model first, then press Done.'))
      return
    end
    o = @wt_opts || {}
    pick_finish(false)
    plan = nil
    begin
      plan = worktop_build(o, groups)
    rescue StandardError => e
      report_error(e)
    end
    return unless plan
    over = plan['pieces'].any? { |pc| pc['stock'].to_f > 0 ? pc['L'] > pc['stock'].to_f + 0.5 : pc['L'] > 4000.5 }
    UI.messagebox(worktop_summary(plan)) if over

  end

  def self.pick_finish(use, key = nil, kind = nil)
    pick_stop
    full = @win_full || @win
    res = use ? @pick_result : nil
    win_anim(full) do
      @win = full
      begin
        @dlg.set_size(full[0], full[1])
        @dlg.set_position([full[2], full[3]])
      rescue StandardError
        nil
      end
      @dlg.execute_script("setMini('off')")
      @dlg.execute_script("onTplWork(#{res.to_json})") if res && key.nil?
      if res && key.to_s =~ /\Astd_(lower|upper)(_l90|_d45)?\z/
        begin
          all, id = tpl_store(res, key.to_s, kind == 'upper' ? 'upper' : 'lower', '')
          tpl_push(all, id)
          @dlg.execute_script("showNote(#{tl('Стандарт сохранён. Открыт изменённый модуль.', 'Standard saved. The updated cabinet is open.').to_json}, false)")
        rescue StandardError => e
          report_error(e)
        end
      end
    end
  end

  def self.open_std_window
    @std_dlg.close if @std_dlg && @std_dlg.visible? rescue nil
    d = UI::HtmlDialog.new(dialog_title: tl('WOODLAB: правка стандарта', 'WOODLAB: edit standard'), width: 320, height: 210,
                           min_width: 300, min_height: 190, resizable: true, style: UI::HtmlDialog::STYLE_UTILITY)
    html = <<~HTML
      <!doctype html><html><head><meta charset="utf-8"><style>
      body{margin:0;padding:16px;font:14px Segoe UI,Arial,sans-serif;background:#eaede6;color:#2b3a30}
      p{margin:0 0 12px;line-height:1.4;font-size:13px}
      button{display:block;width:100%;padding:10px;margin-top:8px;border-radius:9px;font:inherit;font-weight:600;cursor:pointer;border:1px solid #c9d3cb;background:#fff;color:#2b3a30}
      button.main{background:#3f7a58;border-color:#3f7a58;color:#fff}
      </style></head><body>
      <p>#{tl('Отредактируй шкаф в сцене SketchUp, затем нажми кнопку.', 'Edit the cabinet in the SketchUp scene, then press the button.')}</p>
      <button class="main" onclick="sketchup.save()">#{tl('Сохранить как стандарт', 'Save as standard')}</button>
      <button onclick="sketchup.cancel()">#{tl('Отмена', 'Cancel')}</button>
      </body></html>
    HTML
    d.set_html(html)
    d.add_action_callback('save') do |_c|
      @dlg.execute_script("sketchup.tpl_take('', '#{@std_kind || 'lower'}', 'std')") if @dlg
    end
    d.add_action_callback('cancel') do |_c|
      std_edit_cleanup
      @dlg.execute_script('setStdEdit(false)') if @dlg
    end
    @std_dlg = d
    d.show
  end

  def self.std_edit_cleanup
    (@std_dlg.close if @std_dlg) rescue nil
    @std_dlg = nil
    return unless @edit_group || @edit_hidden
    model = Sketchup.active_model
    model.start_operation(tl('Конец правки', 'End edit'), true)
    (@edit_hidden || []).each { |l| l.visible = true if l.valid? }
    model.active_layer = @edit_prev_active if @edit_prev_active && @edit_prev_active.valid? rescue nil
    model.pages.erase(@edit_page) if @edit_page && @edit_page.valid? rescue nil
    @edit_group.erase! if @edit_group && @edit_group.valid?
    l = model.layers['WOODLAB_edit']
    model.layers.remove(l) if l rescue nil
    model.commit_operation
    @edit_group = @edit_page = @edit_hidden = nil
  rescue StandardError
    nil
  end

  # ---------- диалог ----------
  # размер окна подгоняется под экран: помещается целиком, без ручного растягивания
  def self.fit_dialog(sw, sh)
    sw = sw.to_f; sh = sh.to_f
    return unless @dlg && sw > 400 && sh > 300
    w = [[sw - 24, 1240].min, 720].max.round
    h = [[sh - 96, 800].min, 460].max.round
    @dlg.set_size(w, h)
    x = ((sw - w) / 2.0).round; y = [((sh - h) / 2.0 - 20).round, 0].max
    @dlg.set_position([x, y]) rescue nil
    @win = [w, h, x, y]; @screen = [sw, sh]
  rescue StandardError
    nil
  end

  def self.report_error(e)
    puts "ModulV999: #{e.class}: #{e.message}"
    puts e.backtrace.first(6).join("\n")
    where = e.backtrace && e.backtrace.first ? " [#{File.basename(e.backtrace.first.to_s)}]" : ''
    @dlg.execute_script("showFatal(#{(e.message + where).to_json})") if @dlg
  end

  def self.edit_payload(groups)
    return nil if groups.nil? || groups.empty?
    p = normalize(params_of(groups.first) || {})
    { 'params' => p, 'count' => groups.size, 'name' => groups.first.name }
  end

  def self.show_dialog(kind, groups = nil)
    @edit_groups = groups
    if @dlg && @dlg.visible?
      @dlg.bring_to_front
      if groups && !groups.empty?
        @dlg.execute_script("loadEdit(#{edit_payload(groups).to_json})")
      else
        @dlg.execute_script("setKind('#{kind}')")
      end
      return
    end
    @dlg = UI::HtmlDialog.new(
      dialog_title: 'WOODLAB',
      width: 1180, height: 720, min_width: 300, min_height: 130,
      resizable: true, style: UI::HtmlDialog::STYLE_DIALOG
    )
    html = File.read(File.join(File.dirname(__FILE__), 'ui', 'dialog.html'), encoding: 'UTF-8')
    @dlg.set_html(html)

    @dlg.add_action_callback('ready') do |_c, sw, sh|
      begin
        fit_dialog(sw, sh)
        payload = { 'kind' => kind, 'lower' => defaults_for('lower'), 'upper' => defaults_for('upper'),
                    'palette' => PALETTE, 'palette_en' => PALETTE_EN, 'slides' => SLIDE_TYPES, 'slides_en' => SLIDE_EN,
                    'presets' => read_presets, 'materials' => model_materials,
                    'lang' => lang, 'edit' => edit_payload(@edit_groups), 'parts_lib' => read_parts_lib, 'tpls' => tpl_summary, 'tpl_active' => tpl_active, 'colls' => tpl_colls }
        @dlg.execute_script("init(#{payload.to_json})")
        # действие кнопки («Деталировка», «Столешница») выполняется только когда окно полностью загрузилось
        if @pending_js
          js = @pending_js
          @pending_js = nil
          @dlg.execute_script(js)
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('set_lang') do |_c, v|
      set_lang(v)
      @dlg.set_dialog_title('WOODLAB') rescue nil
    end
    @dlg.add_action_callback('refresh_materials') do |_c|
      begin
        @dlg.execute_script("onMaterials(#{model_materials.to_json})")
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('compute') do |_c, json|
      begin
        res = analyze(normalize(JSON.parse(json)))
        @dlg.execute_script("onCompute(#{res.to_json})")
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('place') do |_c, json|
      begin
        place_begin(normalize(JSON.parse(json)))
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('defaults_save') do |_c, kind, json|
      begin
        kind = kind == 'upper' ? 'upper' : 'lower'
        h = JSON.parse(json)
        raise 'bad' unless h.is_a?(Hash)
        all = user_defaults
        all[kind] = h
        user_defaults_write(all)
        @dlg.execute_script("showOk(#{tl('Настройки сохранены', 'Settings saved').to_json})")
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('defaults_reset') do |_c, kind|
      begin
        kind = kind == 'upper' ? 'upper' : 'lower'
        all = user_defaults
        all.delete(kind)
        user_defaults_write(all)
        @dlg.execute_script("onDefaults(#{kind.to_json}, #{(kind == 'upper' ? UPPER_DEFAULTS : LOWER_DEFAULTS).to_json})")
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('build') do |_c, json|
      begin
        p = normalize(JSON.parse(json))
        ok = build(p)
        @dlg.execute_script("showOk(#{tl('Построен: ', 'Built: ').to_json} + #{module_label(p).to_json})") if ok
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('update') do |_c, json|
      begin
        p = normalize(JSON.parse(json))
        g = (@edit_groups || []).find(&:valid?)
        if g.nil?
          gs = find_modules(Sketchup.active_model.selection)
          g = gs.first if gs && !gs.empty?
        end
        if g.nil?
          @dlg.execute_script("showFatal(#{tl('Модуль для редактирования не найден. Выдели модуль и нажми «Редактировать выбранный».', 'The cabinet to edit was not found. Select a cabinet and press Edit selected.').to_json})")
        elsif update_group(g, p)
          @dlg.execute_script("showOk(#{(tl('Обновлён: ', 'Updated: ') + g.name.to_s).to_json})")
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    # изменения только изменённых полей применяются ко всем выделенным модулям
    @dlg.add_action_callback('update_all') do |_c, json|
      begin
        changed = JSON.parse(json)
        groups = (@edit_groups || []).select(&:valid?)
        done = 0
        groups.each do |g|
          base = params_of(g)
          next unless base
          p = normalize(base.merge(changed).merge('lang' => lang))
          done += 1 if update_group(g, p)
        end
        @dlg.execute_script("showOk(#{tl("Обновлено модулей: #{done}", "Cabinets updated: #{done}").to_json})")
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('edit_selected') do |_c|
      begin
        gs = find_modules(Sketchup.active_model.selection)
        if gs.empty?
          @dlg.execute_script("showFatal(#{tl('Выдели модуль, построенный конструктором версии 6.6–7.2, и нажми кнопку ещё раз.', 'Select a cabinet built by Cabinet Builder 6.6-7.2 and press the button again.').to_json})")
        else
          @edit_groups = gs
          @dlg.execute_script("loadEdit(#{edit_payload(gs).to_json})")
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('stop_edit') { |_c| @edit_groups = nil }
    @dlg.add_action_callback('kitchen_list') do |_c|
      begin
        r = kitchen_result
        if r.nil?
          @dlg.execute_script("showFatal(#{tl('В модели нет модулей, построенных конструктором версии 6.6–7.2.', 'There are no cabinets built by Cabinet Builder 6.6-7.2 in the model.').to_json})")
        else
          @last_kitchen = r
          @dlg.execute_script("showKitchen(#{r.to_json})")
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('dtl_data') do |_c|
      begin
        r = dtl_result
        if r.nil?
          @dlg.execute_script("showFatal(#{tl('В модели нет модулей WOODLAB. Построй модуль или выдели готовые.', 'There are no WOODLAB cabinets in the model.').to_json})")
        else
          @last_kitchen = r
          @dlg.execute_script("showDtl(#{r.to_json})")
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('dtl_save') do |_c, json|
      begin
        dtl_settings_write(JSON.parse(json))
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('export_kitchen') do |_c|
      begin
        write_csv(@last_kitchen, @last_kitchen['modules']) if @last_kitchen
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('pdf_begin') do |_c|
      @pdf_buf = []
    end
    @dlg.add_action_callback('pdf_chunk') do |_c, s|
      (@pdf_buf ||= []) << s.to_s
    end
    @dlg.add_action_callback('pdf_end') do |_c, json|
      begin
        meta = JSON.parse(json)
        pages = (@pdf_buf || []).join.split('|').reject(&:empty?)
        @pdf_buf = nil
        save_pdf(pages, meta)
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('export_csv') do |_c, json|
      begin
        export_csv(normalize(JSON.parse(json)))
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('preset_save') do |_c, name, json|
      pr = read_presets
      pr[name.to_s] = JSON.parse(json)
      write_presets(pr)
      @dlg.execute_script("onPresets(#{pr.to_json})")
    end
    @dlg.add_action_callback('preset_delete') do |_c, name|
      pr = read_presets
      pr.delete(name.to_s)
      write_presets(pr)
      @dlg.execute_script("onPresets(#{pr.to_json})")
    end
    @dlg.add_action_callback('worktop') do |_c|
      begin
        @dlg.execute_script("openWt(#{wt_defaults.to_json})")
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('wt_start') do |_c, json|
      begin
        wt_pick_start(JSON.parse(json))
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('wt_done') do |_c|
      begin
        wt_pick_done
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('part_build') do |_c, json|
      begin
        d = JSON.parse(json)
        g = build_custom(d['part'], d['mname'], d['qty'])
        @dlg.execute_script("showOk(#{tl('Деталь создана в модели', 'Part created in the model').to_json})") if g
        @dlg.execute_script("showFatal(#{tl('Проверь размеры детали', 'Check the part dimensions').to_json})") unless g
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('part_lib_save') do |_c, name, json|
      lib = read_parts_lib
      lib[name.to_s] = JSON.parse(json)
      write_parts_lib(lib)
      @dlg.execute_script("onPartLib(#{lib.to_json})")
    end
    @dlg.add_action_callback('part_lib_delete') do |_c, name|
      lib = read_parts_lib
      lib.delete(name.to_s)
      write_parts_lib(lib)
      @dlg.execute_script("onPartLib(#{lib.to_json})")
    end
    note = lambda { |m, err = false| @dlg.execute_script("showNote(#{m.to_json}, #{err})") }
    @dlg.add_action_callback('tpl_take') do |_c, name, kind, target, skey|
      begin
        kind = kind == 'upper' ? 'upper' : 'lower'
        sel = Sketchup.active_model.selection.to_a
        sel = [@edit_group] if sel.empty? && target.to_s == 'std' && @edit_group && @edit_group.valid?
        t = sel.empty? ? nil : tpl_capture(sel, name.to_s.strip, kind)
        if t.nil?
          note.call(tl('Выдели в модели группы или компоненты шкафа (стенки, полки, фасады) и повтори', 'Select the cabinet groups or components (sides, shelves, fronts) in the model and try again'), true)
        else
          all = tpl_all
          if target.to_s == 'work'
            @dlg.execute_script("onTplWork(#{t.to_json})")
            next
          end
          std = target.to_s == 'std'
          if std && skey.to_s =~ /\Astd_(lower|upper)(_l90|_d45)?\z/
            all, id = tpl_store(t, skey.to_s, kind, name.to_s)
          else
            id = "my_#{(Time.now.to_f * 1000).to_i}"
            t['name'] = (t['name'].to_s.empty? ? tl('Шкаф', 'Cabinet') : t['name'])
            all[id] = t
            tpl_write(all)
          end
          std_edit_cleanup if std
          tpl_push(all, id)
          @dlg.execute_script('setStdEdit(false)') if std
          note.call(tl("Взято деталей: #{t['parts'].size}. Размер #{t['w'].round} × #{t['h'].round} × #{t['d'].round} мм. Проверь превью.", "Parts taken: #{t['parts'].size}. Size #{t['w'].round} x #{t['h'].round} x #{t['d'].round} mm. Check the preview."))
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('tpl_save') do |_c, key, kind, name, json|
      begin
        raise 'bad key' unless key.to_s =~ /\Astd_(lower|upper)(_l90|_d45)?\z/
        t = JSON.parse(json)
        kind = kind == 'upper' ? 'upper' : 'lower'
        raise 'empty' unless t['parts'].is_a?(Array) && !t['parts'].empty?
        all, id = tpl_store(t, key.to_s, kind, name.to_s)
        tpl_push(all, id)
        note.call(tl("Сохранён шкаф «#{all[id]['name']}»", "Saved cabinet “#{all[id]['name']}”"))
      rescue StandardError => e
        note.call(tl('Не удалось сохранить: ', 'Could not save: ') + e.message, true)
      end
    end
    @dlg.add_action_callback('tpl_use') do |_c, key, id|
      begin
        raise 'bad key' unless key.to_s =~ /\Astd_(lower|upper)(_l90|_d45)?\z/
        all = tpl_all
        (all['__active'] ||= {})[key.to_s] = id.to_s
        tpl_write(all)
        tpl_push(all, id.to_s)
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('tpl_file') do |_c, kind|
      begin
        path = UI.openpanel(tl('Выбери файл шкафа SketchUp', 'Choose a SketchUp cabinet file'), '', 'SketchUp|*.skp||')
        if path
          model = Sketchup.active_model
          model.start_operation(tl('Чтение файла', 'Read file'), true)
          t = nil
          begin
            defn = model.definitions.load(path)
            t = tpl_capture(defn.entities.to_a, File.basename(path, '.skp'), kind == 'upper' ? 'upper' : 'lower')
          ensure
            model.abort_operation
          end
          if t
            @dlg.execute_script("onTplWork(#{t.to_json})")
            note.call(tl("Из файла взято деталей: #{t['parts'].size}", "Parts taken from the file: #{t['parts'].size}"))
          else
            note.call(tl('В файле нет групп или компонентов с деталями шкафа', 'The file has no groups or components with cabinet parts'), true)
          end
        end
      rescue StandardError => e
        note.call(tl('Не удалось прочитать файл: ', 'Could not read the file: ') + e.message, true)
      end
    end
    @dlg.add_action_callback('tpl_pick') do |_c, kind|
      begin
        pick_start(kind == 'upper' ? 'upper' : 'lower')
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('mini_open') { |_c, key, kind| pick_finish(true, key, kind) }
    @dlg.add_action_callback('mini_cancel') { |_c| place_cancel || pick_finish(false) }
    @dlg.add_action_callback('tpl_delete') do |_c, id|
      begin
        all = tpl_all
        t = all[id.to_s]
        next unless t.is_a?(Hash)
        ok = UI.messagebox(tl("Удалить шкаф «#{t['name']}»?", "Delete cabinet “#{t['name']}”?"), MB_YESNO)
        next unless ok == IDYES
        all.delete(id.to_s)
        (all['__active'] || {}).each { |k, v| all['__active'][k] = '' if v == id.to_s }
        tpl_write(all)
        tpl_push(all, '')
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('tpl_rename') do |_c, id, name|
      begin
        all = tpl_all
        all[id.to_s]['name'] = name.to_s.strip if all[id.to_s] && !name.to_s.strip.empty?
        tpl_write(all)
        tpl_push(all, '')
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('tpl_export') do |_c|
      begin
        all = tpl_all
        out = {}
        all.each { |id, t| out[id] = t.merge('skey' => tpl_skey(id, t)) if t.is_a?(Hash) && t['parts'].is_a?(Array) }
        if out.empty?
          note.call(tl('Список «Мои шкафы» пуст', 'My cabinets list is empty'), true)
        else
          path = UI.savepanel(tl('Сохранить мои шкафы', 'Save my cabinets'), '', 'woodlab_base.json')
          if path
            path += '.json' unless path =~ /\.json\z/i
            File.write(path, JSON.pretty_generate(out), encoding: 'UTF-8')
            note.call(tl('Сохранено: ', 'Saved: ') + path)
          end
        end
      rescue StandardError => e
        note.call(tl('Не удалось сохранить файл: ', 'Could not save the file: ') + e.message, true)
      end
    end
    @dlg.add_action_callback('tpl_import') do |_c|
      begin
        path = UI.openpanel(tl('Открыть файл шкафов', 'Open cabinets file'), '', 'JSON|*.json||')
        if path
          inc = JSON.parse(File.read(path, encoding: 'UTF-8'))
          inc = inc['items'] if inc['items'].is_a?(Hash)
          all = tpl_all
          n = tpl_merge(all, inc, '')
          tpl_write(all)
          tpl_push(all, '')
          note.call(tl("Загружено шкафов: #{n}", "Cabinets loaded: #{n}"))
        end
      rescue StandardError => e
        note.call(tl('Не удалось прочитать файл: ', 'Could not read the file: ') + e.message, true)
      end
    end
    # ---- каталог «Мои модули» и коллекции ----
    @dlg.add_action_callback('coll_new') do |_c, name|
      begin
        name = name.to_s.strip
        next if name.empty?
        all = tpl_all
        all['__colls'] = (all['__colls'].is_a?(Array) ? all['__colls'] : []) | [name]
        tpl_write(all)
        tpl_push(all, '')
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('coll_delete') do |_c, name|
      begin
        name = name.to_s
        next if name.empty?
        next unless UI.messagebox(tl("Удалить коллекцию «#{name}» вместе со всеми модулями?", "Delete collection “#{name}” with all its modules?"), MB_YESNO) == IDYES
        all = tpl_all
        gone = all.select { |_k, x| x.is_a?(Hash) && x['coll'].to_s == name }.keys
        gone.each { |k| all.delete(k) }
        all['__colls'] = (all['__colls'] || []) - [name]
        (all['__active'] || {}).each { |k, v| all['__active'][k] = '' if gone.include?(v) }
        tpl_write(all)
        tpl_push(all, '')
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('coll_save') do |_c, coll, key, kind, name, json|
      begin
        raise 'bad key' unless key.to_s =~ /\Astd_(lower|upper)(_l90|_d45)?\z/
        t = JSON.parse(json)
        raise 'empty' unless t['parts'].is_a?(Array) && !t['parts'].empty?
        all, id = tpl_store(t, key.to_s, kind == 'upper' ? 'upper' : 'lower', name.to_s, coll.to_s)
        tpl_push(all, '')
        note.call(tl("Добавлен модуль «#{all[id]['name']}»", "Module “#{all[id]['name']}” added"))
      rescue StandardError => e
        note.call(tl('Не удалось сохранить: ', 'Could not save: ') + e.message, true)
      end
    end
    @dlg.add_action_callback('coll_file') do |_c, coll|
      begin
        path = UI.openpanel(tl('Выбери файл шкафа SketchUp', 'Choose a SketchUp cabinet file'), '', 'SketchUp|*.skp||')
        if path
          model = Sketchup.active_model
          model.start_operation(tl('Чтение файла', 'Read file'), true)
          t = nil
          begin
            defn = model.definitions.load(path)
            t = tpl_capture(defn.entities.to_a, File.basename(path, '.skp'), 'lower')
          ensure
            model.abort_operation
          end
          if t
            all, id = tpl_store(t, 'std_lower', 'lower', File.basename(path, '.skp'), coll.to_s)
            tpl_push(all, '')
            note.call(tl("Добавлен модуль «#{all[id]['name']}», деталей: #{t['parts'].size}", "Module “#{all[id]['name']}” added, parts: #{t['parts'].size}"))
          else
            note.call(tl('В файле нет групп или компонентов с деталями шкафа', 'The file has no groups or components with cabinet parts'), true)
          end
        end
      rescue StandardError => e
        note.call(tl('Не удалось прочитать файл: ', 'Could not read the file: ') + e.message, true)
      end
    end
    @dlg.add_action_callback('coll_model') do |_c, coll, name|
      begin
        sel = Sketchup.active_model.selection.to_a
        t = sel.empty? ? nil : tpl_capture(sel, name.to_s.strip, 'lower')
        if t.nil?
          note.call(tl('Выдели в модели группы или компоненты шкафа и повтори', 'Select the cabinet groups or components in the model and try again'), true)
        else
          all, id = tpl_store(t, 'std_lower', 'lower', name.to_s, coll.to_s)
          tpl_push(all, '')
          note.call(tl("Добавлен модуль «#{all[id]['name']}», деталей: #{t['parts'].size}", "Module “#{all[id]['name']}” added, parts: #{t['parts'].size}"))
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('coll_copy') do |_c, id|
      begin
        all = tpl_all
        x = all[id.to_s]
        next unless x.is_a?(Hash) && x['parts'].is_a?(Array)
        nid = "my_#{(Time.now.to_f * 1000).to_i}"
        y = JSON.parse(JSON.generate(x)); y['coll'] = ''
        y['name'] = "#{y['name']} (2)" if all.values.any? { |a| a.is_a?(Hash) && a['coll'].to_s == '' && a['name'] == y['name'] && tpl_skey('', a) == tpl_skey(id, x) }
        all[nid] = y
        tpl_write(all)
        tpl_push(all, '')
        note.call(tl("Скопировано в «Мои модули»: #{y['name']}", "Copied to My modules: #{y['name']}"))
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('coll_export') do |_c, coll|
      begin
        all = tpl_all
        items = {}
        all.each { |id, x| items[id] = x.merge('skey' => tpl_skey(id, x)).reject { |k, _v| k == 'coll' } if x.is_a?(Hash) && x['parts'].is_a?(Array) && x['coll'].to_s == coll.to_s }
        if items.empty?
          note.call(tl('В коллекции пока нет модулей', 'The collection is empty'), true)
        else
          nm = coll.to_s.empty? ? tl('Мои модули', 'My modules') : coll.to_s
          path = UI.savepanel(tl('Сохранить коллекцию', 'Save collection'), '', "#{nm.gsub(/[\\\/:*?"<>|]/, '_')}.json")
          if path
            path += '.json' unless path =~ /\.json\z/i
            File.write(path, JSON.pretty_generate('__collection' => nm, 'items' => items), encoding: 'UTF-8')
            note.call(tl('Сохранено: ', 'Saved: ') + path)
          end
        end
      rescue StandardError => e
        note.call(tl('Не удалось сохранить файл: ', 'Could not save the file: ') + e.message, true)
      end
    end
    @dlg.add_action_callback('coll_import') do |_c|
      begin
        path = UI.openpanel(tl('Открыть файл коллекции', 'Open collection file'), '', 'JSON|*.json||')
        if path
          inc = JSON.parse(File.read(path, encoding: 'UTF-8'))
          nm = inc['__collection'].to_s.strip
          nm = File.basename(path, '.*') if nm.empty?
          inc = inc['items'] if inc['items'].is_a?(Hash)
          all = tpl_all
          all['__colls'] = (all['__colls'].is_a?(Array) ? all['__colls'] : []) | [nm]
          n = tpl_merge(all, inc, nm)
          tpl_write(all)
          tpl_push(all, '')
          @dlg.execute_script("openColl(#{nm.to_json})")
          note.call(tl("Коллекция «#{nm}»: модулей #{n}", "Collection “#{nm}”: #{n} modules"))
        end
      rescue StandardError => e
        note.call(tl('Не удалось прочитать файл: ', 'Could not read the file: ') + e.message, true)
      end
    end
    @dlg.add_action_callback('std_edit') do |_c, json|
      begin
        p = normalize(JSON.parse(json).merge('tpl_id' => ''))
        @std_kind = p['kind']
        res = analyze(p)
        if res['errors'].empty?
          std_edit_scene(p, res)
          note.call(tl('Открыта отдельная сцена. Правь геометрию, можно удалить детали и вставить свои. Затем выдели всё и нажми «Сохранить как стандарт»', 'A separate scene is open. Edit the geometry, delete parts or paste your own. Then select everything and press "Save as standard"'))
          @dlg.execute_script('setStdEdit(true)')
          open_std_window
        else
          note.call(res['errors'].first, true)
        end
      rescue StandardError => e
        report_error(e)
      end
    end
    @dlg.add_action_callback('close') { |_c| @dlg.close }
    @dlg.show
  end

  def self.edit_selected
    gs = find_modules(Sketchup.active_model.selection)
    if gs.empty?
      UI.messagebox(tl('Выдели модуль, построенный конструктором версии 6.6–7.2 (щёлкни по нему или по любой его детали), и нажми кнопку ещё раз. Модули, построенные в более ранних версиях, параметров не хранят.',
                       'Select a cabinet built by Cabinet Builder 6.6-7.2 (click it or any of its parts) and press the button again. Cabinets built by earlier versions do not store parameters.'))
      return
    end
    kind = (params_of(gs.first) || {})['kind'] == 'upper' ? 'upper' : 'lower'
    show_dialog(kind, gs)
  end

  # ---------- контекстное меню (кнопки и меню создаёт boot.rb, чтобы они появлялись даже если main.rb не загрузился) ----------
  unless file_loaded?(__FILE__)
    ru = Sketchup.get_locale.to_s =~ /\Aru/i
    UI.add_context_menu_handler do |menu|
      begin
        menu.add_item(ru ? 'Редактировать в конструкторе' : 'Edit in Cabinet Builder') { edit_selected } unless find_modules(Sketchup.active_model.selection).empty?
      rescue StandardError
        nil
      end
    end
    file_loaded(__FILE__)
  end
end
