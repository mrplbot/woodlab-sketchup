# encoding: UTF-8
# Шаблоны корпусов: "Моя база", корпус из модели SketchUp, правка стандарта
module ModulV999
  TPL_KEY = 'templates_v84'

  def self.tpl_file
    base = ENV['APPDATA'] || ENV['HOME'] || Dir.home
    File.join(base, 'WOODLAB', 'templates.json')
  end

  # база шаблонов: файл в папке пользователя (надёжно), запасной вариант: настройки SketchUp
  def self.tpl_all
    f = tpl_file
    if File.exist?(f)
      h = JSON.parse(File.read(f, encoding: 'UTF-8'))
      return h if h.is_a?(Hash)
    end
    h = JSON.parse(Sketchup.read_default(ATTR, TPL_KEY, '{}').to_s.dup.force_encoding('UTF-8'))
    h.is_a?(Hash) ? h : {}
  rescue StandardError
    {}
  end

  def self.tpl_write(h)
    js = JSON.generate(h)
    begin
      require 'fileutils'
      FileUtils.mkdir_p(File.dirname(tpl_file))
      File.write(tpl_file, js, encoding: 'UTF-8')
    rescue StandardError
      nil
    end
    begin
      Sketchup.write_default(ATTR, TPL_KEY, js)
    rescue StandardError
      nil
    end
  end

  def self.tpl_get(id)
    return nil if id.to_s.empty?
    t = tpl_all[id.to_s]
    t.is_a?(Hash) && t['parts'].is_a?(Array) ? t : nil
  end

  def self.tpl_skey(id, t)
    return t['skey'] if t['skey'].to_s != ''
    id.to_s =~ /\Astd_(lower|upper)(_l90|_d45)?\z/ ? id.to_s : ''
  end

  def self.tpl_summary(all = nil)
    (all || tpl_all).select { |_id, t| t.is_a?(Hash) && t['parts'].is_a?(Array) }.map do |id, t|
      { 'id' => id, 'name' => t['name'], 'kind' => t['kind'], 'skey' => tpl_skey(id, t), 'coll' => t['coll'].to_s, 'w' => t['w'], 'h' => t['h'], 'd' => t['d'], 'fixed' => t['fixed'] ? true : false, 'fronts' => t['fronts'], 'front_sig' => t['front_sig'], 'parts' => t['parts'] }
    end
  end

  # какой шкаф выбран для каждой формы: {'std_lower'=>'my_123', ...}; '' = стандарт по умолчанию
  def self.tpl_active(all = nil)
    all ||= tpl_all
    act = all['__active'].is_a?(Hash) ? all['__active'].dup : {}
    all.each do |id, t|
      next unless t.is_a?(Hash) && t['parts'].is_a?(Array) && id.to_s =~ /\Astd_/
      act[id] = id unless act.key?(id)
    end
    act.select { |_k, v| v.to_s == '' || (all[v].is_a?(Hash) && all[v]['parts'].is_a?(Array)) }
  end

  def self.tpl_colls(all = nil)
    all ||= tpl_all
    names = all['__colls'].is_a?(Array) ? all['__colls'].map(&:to_s) : []
    all.each { |_id, x| names << x['coll'].to_s if x.is_a?(Hash) && x['parts'].is_a?(Array) && x['coll'].to_s != '' }
    names.reject(&:empty?).uniq
  end

  # сохранить шкаф под именем: то же имя той же формы и коллекции обновляется, новое добавляется
  def self.tpl_store(t, key, kind, name, coll = '')
    all = tpl_all
    name = name.to_s.strip
    name = tl('Мой шкаф', 'My cabinet') if name.empty?
    coll = coll.to_s
    id = all.keys.find { |k| a = all[k]; a.is_a?(Hash) && a['parts'].is_a?(Array) && tpl_skey(k, a) == key && a['name'] == name && a['coll'].to_s == coll }
    id ||= "my_#{(Time.now.to_f * 1000).to_i}"
    t['kind'] = kind; t['name'] = name; t['skey'] = key; t['coll'] = coll
    all[id] = t
    (all['__active'] ||= {})[key] = id if coll == ''
    tpl_write(all)
    [all, id]
  end

  def self.tpl_push(all, sel = '')
    return unless @dlg
    @dlg.execute_script("onTpls(#{tpl_summary(all).to_json}, #{sel.to_s.to_json}, #{tpl_active(all).to_json}, #{tpl_colls(all).to_json})")
  end

  # влить записи из файла в коллекцию coll; при совпадении имени спрашивает; возвращает число добавленных
  def self.tpl_merge(all, inc, coll)
    n = 0
    inc.each do |id, x|
      next unless x.is_a?(Hash) && x['parts'].is_a?(Array) && x['w'].to_f > 0 && x['h'].to_f > 0 && x['d'].to_f > 0
      key = tpl_skey(id, x)
      key = 'std_lower' if key == ''
      x = x.merge('skey' => key, 'coll' => coll.to_s)
      name = x['name'].to_s.strip
      name = tl('Мой шкаф', 'My cabinet') if name.empty?
      x['name'] = name
      same = all.keys.find { |k| a = all[k]; a.is_a?(Hash) && a['parts'].is_a?(Array) && tpl_skey(k, a) == key && a['name'] == name && a['coll'].to_s == coll.to_s }
      nid = "my_#{(Time.now.to_f * 1000).to_i}_#{n}"
      if same
        r = UI.messagebox(tl("Шкаф «#{name}» уже есть.\n\nДа — заменить\nНет — оставить оба\nОтмена — пропустить", "Cabinet “#{name}” already exists.\n\nYes - replace\nNo - keep both\nCancel - skip"), MB_YESNOCANCEL)
        if r == IDYES
          nid = same
        elsif r == IDNO
          x['name'] = "#{name} (2)"
        else
          next
        end
      end
      all[nid] = x
      n += 1
    end
    n
  end

  def self.tpl_classify(name)
    n = name.to_s.downcase
    return 'leg' if n =~ /ножк|leg/
    return 'handle' if n =~ /ручк|handle/
    return 'hdf' if n =~ /двп|hdf|задн.*стен|back/
    return 'facade' if n =~ /фасад|двер|front|door|цоколь/
    'carcass'
  end

  # прямоугольные детали из выбранных групп/компонентов (вложенные разворачиваются до самых мелких)
  def self.tpl_leaves(sel)
    out = []
    walk = lambda do |ents, tr|
      ents.each do |e|
        next unless e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance)
        t = tr * e.transformation
        defn = e.definition
        kids = defn.entities.select { |k| k.is_a?(Sketchup::Group) || k.is_a?(Sketchup::ComponentInstance) }
        if kids.empty?
          bb = defn.bounds
          next if bb.empty?
          pts = (0..7).map { |i| bb.corner(i).transform(t) }
          nm = e.name.to_s.strip
          nm = defn.name.to_s if nm.empty?
          out << { 'name' => nm, 'lo' => [0, 1, 2].map { |a| pts.map { |q| q[a] }.min.to_mm },
                   'hi' => [0, 1, 2].map { |a| pts.map { |q| q[a] }.max.to_mm } }
        else
          walk.call(kids, t)
        end
      end
    end
    items = sel.to_a.select { |e| e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance) }
    # один выбранный шкаф: берём его собственные оси (так и модуль плагина, повёрнутый в модели, читается правильно)
    if items.size == 1
      kids = items[0].definition.entities.select { |k| k.is_a?(Sketchup::Group) || k.is_a?(Sketchup::ComponentInstance) }
      items = kids unless kids.empty?
    end
    walk.call(items, Geom::Transformation.new)
    out
  end

  def self.tpl_capture(sel, name, kind)
    lv = tpl_leaves(sel).select { |l| (0..2).all? { |a| l['hi'][a] - l['lo'][a] > 0.05 } }
    return nil if lv.empty?
    ox = lv.map { |l| l['lo'][0] }.min
    oy = lv.map { |l| l['lo'][1] }.min
    legs, body = lv.partition { |l| tpl_classify(l['name']) == 'leg' }
    body = lv if body.empty?; legs = [] if body.equal?(lv)
    oz = body.map { |l| l['lo'][2] }.min
    parts = []
    mk = lambda do |l, cls|
      x, y, z = l['lo'][0] - ox, l['lo'][1] - oy, l['lo'][2] - oz
      dx, dy, dz = (0..2).map { |a| l['hi'][a] - l['lo'][a] }
      mat = { 'leg' => 'metal', 'handle' => 'metal', 'hdf' => 'hdf', 'facade' => 'facade' }[cls] || 'carcass'
      edge = case cls
             when 'hdf', 'leg', 'handle' then 0
             when 'facade' then 2 * (dx + dz + dy - [dx, dy, dz].min)
             else [dx, dy, dz].sort[1..2].max
             end
      cut = !%w[leg handle].include?(cls)
      { 'name' => l['name'], 'mat' => mat, 'x' => x.round(1), 'y' => y.round(1), 'z' => z.round(1),
        'dx' => dx.round(1), 'dy' => dy.round(1), 'dz' => dz.round(1),
        'kind' => (cls == 'leg' ? 'leg' : cls == 'handle' ? 'handle' : 'panel'), 'cut' => cut,
        'edge' => edge.round(0), 'grp' => (cls == 'facade' ? 'Фасады' : (cls == 'leg' || cls == 'handle') ? 'Фурнитура' : 'Корпус'),
        'cls' => cls }
    end
    body.each { |l| parts << mk.call(l, tpl_classify(l['name'])) }
    legs.each { |l| parts << mk.call(l.merge('lo' => [l['lo'][0], l['lo'][1], oz + (l['lo'][2] - oz)], 'hi' => l['hi']), 'leg') } if kind == 'lower'
    bw = body.map { |l| l['hi'][0] }.max - ox
    bd = body.map { |l| l['hi'][1] }.max - oy
    bh = body.map { |l| l['hi'][2] }.max - oz
    { 'name' => name, 'kind' => kind, 'w' => bw.round(1), 'h' => bh.round(1), 'd' => bd.round(1),
      'fronts' => (parts.any? { |q| tpl_front?(q) } ? 'own' : 'plugin'), 'parts' => parts }
  end

  def self.tpl_axis(lo, hi, tot, ntot)
    return [lo, hi] if (ntot - tot).abs < 0.01
    s = hi - lo
    big = s > 0.6 * tot
    if lo <= 0.5 && hi >= tot - 0.5 then [0.0, ntot]
    elsif lo <= 0.5 && big then [lo, hi + ntot - tot]
    elsif hi >= tot - 0.5 && big then [lo, hi + ntot - tot]
    elsif lo <= 0.5 then [lo, hi]
    elsif hi >= tot - 0.5 then [lo + ntot - tot, hi + ntot - tot]
    elsif big then [lo, hi + ntot - tot]
    else
      c = (lo + hi) / 2.0 * ntot / tot
      [c - s / 2.0, c + s / 2.0]
    end
  end

  FRONT_RE = /ящик|направляющ|ручк|петл|фасад|двер|подъ[её]м|амортиз|газов|hinge|slide|handle|drawer|door|lift|front/i

  def self.tpl_front?(q)
    q['mat'] == 'facade' || q['kind'] == 'handle' || q['name'].to_s =~ FRONT_RE ? true : false
  end

  def self.generate_template(p)
    t0 = p['tpl_inline'].is_a?(Hash) ? p['tpl_inline'] : tpl_get(p['tpl_id'])
    if t0 && %w[plugin saved].include?(t0['fronts']) && !t0['fixed'] && !(t0['fronts'] == 'saved' && p['fsig'].to_s == t0['front_sig'].to_s)
      own = generate_template_parts(p, t0).reject { |q| tpl_front?(q) }
      std = generate_rect(p.merge('tpl_id' => '', 'tpl_inline' => nil, 'shelves' => 0))
      return own + std.select { |q| tpl_front?(q) }
    end
    generate_template_parts(p, t0)
  end

  def self.generate_template_parts(p, t = nil)
    t ||= p['tpl_inline'].is_a?(Hash) ? p['tpl_inline'] : tpl_get(p['tpl_id'])
    return [] unless t && t['parts'].is_a?(Array)
    tw, th, td = t['w'].to_f, t['h'].to_f, t['d'].to_f
    return [] if tw <= 0 || th <= 0 || td <= 0
    nw, nh, nd = p['w'], p['h'], p['d']
    z0 = p['kind'] == 'upper' ? p['hang'] : p['leg_h']
    if t['fixed']
      return t['parts'].map do |q|
        o = q.dup
        leg = q['kind'] == 'leg'
        o['z'] = leg ? 0.0 : q['z'].to_f + z0
        o['dz'] = z0 if leg
        o['anim'] = []; o['cut'] = q['cut'] != false; o['kind'] ||= 'panel'
        o['edge'] = q['edge'].to_f
        if q['es'].is_a?(Array) && !q['pts']
          ds = [q['dx'], q['dy'], q['dz']].map(&:to_f).sort.reverse
          o['edge'] = q['es'][0].to_i.clamp(0, 2) * ds[0] + q['es'][1].to_i.clamp(0, 2) * ds[1]
        end
        o['grp'] ||= 'Корпус'
        o.delete('es'); o
      end
    end
    t['parts'].map do |q|
      x = tpl_axis(q['x'], q['x'] + q['dx'], tw, nw)
      y = tpl_axis(q['y'], q['y'] + q['dy'], td, nd)
      if q['kind'] == 'leg'
        mg = lambda { |lo, dd, tot, nt| lo + dd / 2.0 < tot / 2.0 ? [lo, lo + dd] : [nt - (tot - lo), nt - (tot - lo) + dd] }
        x = mg.call(q['x'], q['dx'], tw, nw); y = mg.call(q['y'], q['dy'], td, nd)
        { 'name' => q['name'], 'mat' => 'metal', 'x' => x[0], 'y' => y[0], 'z' => 0.0, 'dx' => x[1] - x[0], 'dy' => y[1] - y[0],
          'dz' => z0, 'kind' => 'leg', 'cut' => false, 'edge' => 0, 'anim' => [], 'grp' => 'Фурнитура', 'cd' => nil }
      else
        z = tpl_axis(q['z'], q['z'] + q['dz'], th, nh)
        edge = q['edge'].to_f
        od = [q['dx'], q['dy'], q['dz']]; nd2 = [x[1] - x[0], y[1] - y[0], z[1] - z[0]]
        if q['mat'] == 'facade'
          a = od.sum - od.min; b = nd2.sum - nd2.min
        else
          a = od.max; b = nd2.max
        end
        edge *= b / a if a > 0 && edge > 0
        if q['es'].is_a?(Array)
          ds = nd2.sort.reverse
          edge = q['es'][0].to_i.clamp(0, 2) * ds[0] + q['es'][1].to_i.clamp(0, 2) * ds[1]
        end
        { 'name' => q['name'], 'mat' => q['mat'], 'x' => x[0], 'y' => y[0], 'z' => z[0] + z0,
          'dx' => x[1] - x[0], 'dy' => y[1] - y[0], 'dz' => z[1] - z[0],
          'kind' => q['kind'] || 'panel', 'cut' => q['cut'] != false, 'edge' => edge, 'anim' => [],
          'grp' => q['grp'] || 'Корпус', 'cd' => nil }
      end
    end
  end
end
