# encoding: UTF-8
# Угловые модули: 90° из двух прямых модулей с фальш-планкой и пятиугольный 45° с диагональной дверью.
# Координаты: габарит [0,w] x [0,w2], стены сзади (y = w2) и справа (x = w).
module ModulV999
  def self.corner_shape(p)
    mt = p['kind'] == 'lower' ? p['mtype'] : 'base'
    mt == 'base' && %w[l90 d45].include?(p['shape']) ? p['shape'] : 'rect'
  end

  # прямоугольник для столешницы и размещения: габарит по плану
  def self.footprint_depth(p)
    corner_shape(p) == 'rect' ? p['d'] : p['w2']
  end

  # ---------- угол из двух прямых модулей с фальш-планкой ----------
  def self.duo_dm(wb, p)
    ok = door_modes_for(wb)
    return '2' if ok.include?('2')
    ok.include?(p['corner_hand'] == 'R' ? '1R' : '1L') ? (p['corner_hand'] == 'R' ? '1R' : '1L') : ok.first
  end

  def self.generate_duo(p)
    w = p['w']; w2 = p['w2']; d = p['d']; t = p['t']; sp = p['spacer'].to_f
    h = p['h']
    z0 = p['kind'] == 'upper' ? p['hang'] : p['leg_h']
    cornerB = p['duo_corner'] != 'A'
    wa = cornerB ? w - d - sp : w
    lb = cornerB ? w2 : w2 - d - sp
    return [] if wa < 150 || lb < 150
    mk = lambda do |wd, front, first, frame|
      q = p.merge('shape' => 'rect', 'w' => wd, 'd' => d, 'front' => front, 'corner' => 'none', 'blind' => 0,
                  'custom_parts' => first ? p['custom_parts'] : [], 'lift_n' => 0)
      q['back'] = 'open' if frame
      q['door_mode'] = duo_dm(wd, p)
      q['drawer_set'] = p['drawer_set']
      generate_rect(q)
    end
    pa = mk.call(wa, p['duo_fa'], true, p['frame_a'])
    pb = mk.call(lb, p['duo_fb'], false, p['frame_b'])
    out = []
    pa.each do |q|
      q['y'] += (w2 - d)
      q['anim'] = (q['anim'] || []).map { |s| s['t'] == 'rz' ? s.merge('py' => s['py'] + (w2 - d)) : s }
      q['mod'] = 'A'
      out << q
    end
    x0 = w - d
    y0 = cornerB ? w2 : w2 - d - sp
    pb.each do |q|
      n = q.dup
      n['x'] = x0 + q['y']; n['y'] = y0 - q['x'] - q['dx']; n['dx'] = q['dy']; n['dy'] = q['dx']
      n['anim'] = (q['anim'] || []).map do |s|
        case s['t']
        when 'rz' then s.merge('px' => x0 + s['py'], 'py' => y0 - s['px'])
        when 'ty' then s.merge('t' => 'tx')
        else s
        end
      end
      n['mod'] = 'B'
      out << n
    end
    if sp >= 5
      if cornerB
        out << { 'name' => 'Фальш-планка', 'mat' => 'carcass', 'x' => wa, 'y' => w2 - d, 'z' => z0, 'dx' => sp, 'dy' => t, 'dz' => h,
                 'kind' => 'panel', 'cut' => true, 'edge' => h, 'anim' => [], 'grp' => 'Корпус', 'cd' => nil, 'rot' => nil, 'pts' => nil, 'mod' => 'S' }
      else
        out << { 'name' => 'Фальш-планка', 'mat' => 'carcass', 'x' => w - d, 'y' => w2 - d - sp, 'z' => z0, 'dx' => t, 'dy' => sp, 'dz' => h,
                 'kind' => 'panel', 'cut' => true, 'edge' => h, 'anim' => [], 'grp' => 'Корпус', 'cd' => nil, 'rot' => nil, 'pts' => nil, 'mod' => 'S' }
      end
    end
    out
  end

  def self.generate_corner(p)
    return generate_duo(p) if corner_shape(p) == 'l90'
    parts = []
    shape = corner_shape(p)
    kind = p['kind']
    w = p['w']; w2 = p['w2']; h = p['h']; d = p['d']; t = p['t']
    gap = p['gap']; eg = p['edge_gap']; ft = p['ft']
    z0 = kind == 'upper' ? p['hang'] : p['leg_h']
    front = p['front']
    zin0 = z0 + t
    zin1 = z0 + h - t
    hi = zin1 - zin0

    add = lambda do |name, mat, x, y, z, dx, dy, dz, o = nil|
      o ||= {}
      parts << {
        'name' => name, 'mat' => mat, 'x' => x, 'y' => y, 'z' => z, 'dx' => dx, 'dy' => dy, 'dz' => dz,
        'kind' => (o['kind'] || 'panel'), 'cut' => (o.key?('cut') ? o['cut'] : true),
        'edge' => (o['edge'] || 0), 'anim' => (o['anim'] || []), 'grp' => (o['grp'] || 'Корпус'),
        'cd' => o['cd'], 'rot' => o['rot'], 'pts' => o['pts']
      }
    end
    hw = { 'kind' => 'handle', 'cut' => false, 'grp' => 'Фурнитура' }
    hlen = p['handle_cc'] + 32
    bar = p['handle'] == 'bar'
    mode = p['handle_pos']
    mode = (kind == 'lower' ? 'top' : 'bottom') if mode == 'auto'

    # полки: равномерно между дном и крышкой
    nsh = p['shelves'].to_i
    shelf_z = (1..nsh).map { |i| zin0 + hi / (nsh + 1.0) * i - t / 2.0 }

    # ручка: вдоль оси x (ax = :x) или y; длина door_len, hinge_far = ручка у дальнего конца
    handle_z = lambda do |dh, zb|
      hv = [hlen, dh - 100].min
      case mode
      when 'top' then [zb + dh - 50 - hv, hv]
      when 'mid' then [zb + dh / 2.0 - hv / 2.0, hv]
      else [zb + 50, hv]
      end
    end
    zb = z0 + eg
    dh = h - 2 * eg

    # задние стенки: сплошные панели или открытый каркас (под мойку: царги и угловые стойки)
    back_walls = lambda do
      if p['frame_back']
        rh = 100.0
        add.('Царга задняя A (верх)', 'carcass', t, w2 - t, zin1 - rh, w - 2 * t, t, rh)
        add.('Царга задняя A (низ)', 'carcass', t, w2 - t, zin0, w - 2 * t, t, rh)
        add.('Царга задняя B (верх)', 'carcass', w - t, t, zin1 - rh, t, w2 - 2 * t, rh)
        add.('Царга задняя B (низ)', 'carcass', w - t, t, zin0, t, w2 - 2 * t, rh)
        add.('Стойка угловая A', 'carcass', w - t - rh, w2 - t, zin0 + rh, rh, t, hi - 2 * rh)
        add.('Стойка угловая B', 'carcass', w - t, w2 - t - rh, zin0 + rh, t, rh, hi - 2 * rh)
      else
        add.('Стенка крыла A', 'carcass', t, w2 - t, zin0, w - 2 * t, t, hi)
        add.('Стенка крыла B', 'carcass', w - t, t, zin0, t, w2 - 2 * t, hi)
      end
    end

    # ---- 45° ----
    upper45 = kind == 'upper'
    pent = [[0, w2], [w, w2], [w, 0], [w - d, 0], [0, w2 - d]]
    diag_len = Math.sqrt((w - d)**2 + (w2 - d)**2)
    xt = (w - d) * (1 - t / (w2 - d).to_f)
    yt = (w2 - d) * (1 - t / (w - d).to_f)
    sp = [[t, w2 - t], [w - t, w2 - t], [w - t, t], [xt, t], [t, yt]]
    if upper45
      # верхний: боковины на полную высоту (одинаковые 720 x 300), остальное внутри, фасад закрывает накладкой
      add.('Боковина', 'carcass', 0, w2 - d, z0, t, d, h, { 'edge' => h })
      add.('Боковина', 'carcass', w - d, 0, z0, d, t, h, { 'edge' => h })
      add.('Дно (угол 45°)', 'carcass', 0, 0, z0, w - 2 * t, w2 - 2 * t, t, { 'edge' => 0, 'pts' => sp, 'cd' => [w - 2 * t, w2 - 2 * t, t] })
      add.('Крышка (угол 45°)', 'carcass', 0, 0, z0 + h - t, w - 2 * t, w2 - 2 * t, t, { 'edge' => 0, 'pts' => sp, 'cd' => [w - 2 * t, w2 - 2 * t, t] })
    else
      add.('Дно (угол 45°)', 'carcass', 0, 0, z0, w, w2, t, { 'edge' => diag_len, 'pts' => pent, 'cd' => [w, w2, t] })
      add.('Крышка (угол 45°)', 'carcass', 0, 0, z0 + h - t, w, w2, t, { 'edge' => diag_len, 'pts' => pent, 'cd' => [w, w2, t] })
      add.('Боковина левая', 'carcass', 0, w2 - d, zin0, t, d, hi, { 'edge' => hi })
      add.('Боковина правая', 'carcass', w - d, 0, zin0, d, t, hi, { 'edge' => hi })
    end
    back_walls.call
    vx = (w - d).to_f; vy = -(w2 - d).to_f
    diag = Math.sqrt(vx * vx + vy * vy)
    ang = Math.atan2(vy, vx) * 180.0 / Math::PI
    shelf_z.each_with_index do |zz, i|
      add.("Полка #{i + 1} (угол 45°)", 'carcass', 0, 0, zz, w - 2 * t, w2 - 2 * t, t, { 'edge' => diag, 'pts' => sp, 'cd' => [w - 2 * t, w2 - 2 * t, t] })
    end
    if front == 'doors'
      ux = Math.cos(ang * Math::PI / 180.0); uy = Math.sin(ang * Math::PI / 180.0)
      rot = { 'ang' => ang, 'px' => 0, 'py' => w2 - d }
      ovl = p['overlay']
      if upper45
        s0 = -(ovl - eg)
        dl = diag + 2 * (ovl - eg)
      else
        # нижний: дверь целиком внутри габарита (передние углы не выступают за боковины)
        s0 = [eg, ft * (-uy) / ux + 1.0].max
        s1 = [diag - eg, ((w2 - d) - ft * ux) / (-uy) - 1.0].min
        dl = s1 - s0
      end
      piv = lambda { |sx, sg| [{ 't' => 'rz', 'px' => sx * ux, 'py' => w2 - d + sx * uy, 'sign' => sg, 'k' => 1.75 }] }
      hand = p['corner_hand']
      mkdoor = lambda do |name, xs, len, anim|
        add.(name, 'facade', xs, w2 - d - ft, zb, len, ft, dh, { 'edge' => 2 * (len + dh), 'anim' => anim, 'grp' => 'Фасады', 'rot' => rot })
      end
      mkhandle = lambda do |xs, len, at_end, anim|
        return unless bar
        if p['handle_dir'] == 'horizontal'
          zc = mode == 'top' ? zb + dh - 35 : (mode == 'mid' ? zb + dh / 2.0 : zb + 35)
          hl = [hlen, len - 20].min
          add.('Ручка', 'metal', xs + len / 2.0 - hl / 2.0, w2 - d - ft - 14, zc - 5, hl, 14, 10, hw.merge('anim' => anim, 'rot' => rot))
        else
          hz, hv = handle_z.call(dh, zb)
          add.('Ручка', 'metal', (at_end ? xs + len - 40 : xs + 30), w2 - d - ft - 14, hz, 10, 14, hv, hw.merge('anim' => anim, 'rot' => rot))
        end
      end
      if p['diag_n'].to_i == 2
        leaf = (dl - gap) / 2.0
        a1 = piv.call(s0, -1)
        a2 = piv.call(s0 + dl, 1)
        mkdoor.call('Дверь диагональная левая (петли слева)', s0, leaf, a1)
        mkdoor.call('Дверь диагональная правая (петли справа)', s0 + leaf + gap, leaf, a2)
        mkhandle.call(s0, leaf, true, a1)
        mkhandle.call(s0 + leaf + gap, leaf, false, a2)
      elsif hand == 'R'
        a = piv.call(s0 + dl, 1)
        mkdoor.call('Дверь диагональная (петли справа)', s0, dl, a)
        mkhandle.call(s0, dl, false, a)
      else
        a = piv.call(s0, -1)
        mkdoor.call('Дверь диагональная (петли слева)', s0, dl, a)
        mkhandle.call(s0, dl, true, a)
      end
    end
    leg_pts = [[40, w2 - 40], [w - 40, w2 - 40], [w - 40, 40], [40, w2 - d + 40], [w - d + 40, 40]]

    # ножки или цоколь (нижний модуль)
    if kind == 'lower'
      lh = p['leg_h']
      if p['legs'].to_i > 0
        leg_pts.first(p['legs'].to_i).each_with_index do |(x, y), i|
          add.("Ножка #{i + 1}", 'metal', x - LEG_D / 2.0, y - LEG_D / 2.0, 0, LEG_D, LEG_D, lh,
               { 'kind' => 'leg', 'cut' => false, 'grp' => 'Фурнитура' })
        end
      end
    end
    parts
  end

  # ---------- проверка пересечения открывающихся фасадов ----------
  def self.anim_pt(pt, steps, k)
    x, y = pt
    steps.each_with_index do |s, i|
      next unless s['t'] == 'rz'
      px = s['px']; py = s['py']
      if s['follow'] && i > 0
        px, py = anim_pt([px, py], steps[0, i], k)
      end
      a = s['sign'] * k * (s['k'] || 1.75)
      c = Math.cos(a); sn = Math.sin(a)
      dx = x - px; dy = y - py
      x = px + dx * c - dy * sn
      y = py + dx * sn + dy * c
    end
    [x, y]
  end

  def self.part_poly(q, k)
    pts = [[q['x'], q['y']], [q['x'] + q['dx'], q['y']], [q['x'] + q['dx'], q['y'] + q['dy']], [q['x'], q['y'] + q['dy']]]
    if q['rot']
      r = q['rot']; a = r['ang'] * Math::PI / 180.0
      c = Math.cos(a); sn = Math.sin(a)
      pts = pts.map { |x, y| dx = x - r['px']; dy = y - r['py']; [r['px'] + dx * c - dy * sn, r['py'] + dx * sn + dy * c] }
    end
    pts.map { |pt| anim_pt(pt, q['anim'], k) }
  end

  def self.sat_overlap?(a, b)
    [a, b].each do |poly|
      poly.each_with_index do |p1, i|
        p2 = poly[(i + 1) % poly.size]
        nx = p2[1] - p1[1]; ny = p1[0] - p2[0]
        ln = Math.sqrt(nx * nx + ny * ny)
        next if ln < 1e-9
        nx /= ln; ny /= ln
        pa = a.map { |x, y| x * nx + y * ny }; pb = b.map { |x, y| x * nx + y * ny }
        return false if pa.max <= pb.min + 0.5 || pb.max <= pa.min + 0.5
      end
    end
    true
  end

  def self.corner_clash(p, parts, l)
    return [] unless p['front'] == 'doors' || corner_shape(p) == 'l90'
    mov = parts.select { |q| q['anim'].is_a?(Array) && !q['anim'].empty? && q['dz'] > 0 }
    return [] if mov.size < 2
    hit = nil
    mov.combination(2) do |a, b|
      next if a['anim'] == b['anim']
      next if a['mod'] && b['mod'] && a['mod'] != b['mod']
      next if a['anim'].size < b['anim'].size && b['anim'][0, a['anim'].size] == a['anim']
      next if b['anim'].size < a['anim'].size && a['anim'][0, b['anim'].size] == b['anim']
      next if a['z'] + a['dz'] <= b['z'] || b['z'] + b['dz'] <= a['z']
      (1..20).each do |i|
        k = i / 20.0
        if sat_overlap?(part_poly(a, k), part_poly(b, k))
          hit ||= [p["lang"] == "en" ? trname(p, a["name"]) : a["name"], p["lang"] == "en" ? trname(p, b["name"]) : b["name"]]
          break
        end
      end
      break if hit
    end
    return [] unless hit
    [l.("Открытые одновременно «#{hit[0]}» и «#{hit[1]}» упираются друг в друга: открывай по одной или выбери «Книжку»", "When opened together \"#{hit[0]}\" and \"#{hit[1]}\" hit each other: open one at a time or choose the bi-fold")]
  end

  def self.corner_checks(p, l)
    errors = []
    warnings = []
    return [errors, warnings] if corner_shape(p) == 'rect'
    w = p['w']; w2 = p['w2']; d = p['d']
    if corner_shape(p) == 'l90'
      sp = p['spacer'].to_f
      wa = p['duo_corner'] == 'A' ? w : w - d - sp
      lb = p['duo_corner'] == 'A' ? w2 - d - sp : w2
      errors << l.('Модуль слишком короткий: вдоль каждой стены должно оставаться не меньше 250 мм', 'A unit is too short: at least 250 mm must remain along each wall') if wa < 250 || lb < 250
      errors << l.('Глубина слишком мала', 'Depth is too small') if d < 150
      return [errors, warnings]
    end
    errors << l.('Крылья слишком короткие: длина каждого крыла должна быть больше глубины минимум на 250 мм', 'The wings are too short: each wing must be at least 250 mm longer than the depth') if w - d < 250 || w2 - d < 250
    errors << l.('Глубина слишком мала', 'Depth is too small') if d < 150
    if errors.empty? && p['front'] == 'doors'
      dl = Math.sqrt((w - d)**2 + (w2 - d)**2) - 2 * p['edge_gap'] - p['t']
      dl += 2 * (p['overlay'] + p['t']) if p['kind'] == 'upper'
      dl = (dl - p['gap']) / 2.0 if p['diag_n'].to_i == 2
      warnings << l.("Диагональная створка шириной #{dl.round} мм шире 600 мм", "The diagonal leaf is #{dl.round} mm wide, wider than 600 mm") if dl > 600
    end
    [errors, warnings]
  end

  # ---------- свои детали ----------
  CUSTOM_MATS = %w[carcass facade hdf].freeze

  def self.clean_custom(c)
    return nil unless c.is_a?(Hash)
    l = c['l'].to_f; w = c['w'].to_f; t = c['t'].to_f
    return nil if l <= 0 || w <= 0 || t <= 0
    ed = c['edge'].is_a?(Hash) ? c['edge'] : {}
    {
      'name' => c['name'].to_s.strip.empty? ? 'Деталь' : c['name'].to_s.strip[0, 60],
      'mat' => CUSTOM_MATS.include?(c['mat']) ? c['mat'] : 'carcass',
      'orient' => %w[horizontal vertical front].include?(c['orient']) ? c['orient'] : 'horizontal',
      'l' => l, 'w' => w, 't' => t, 'x' => c['x'].to_f, 'y' => c['y'].to_f, 'z' => c['z'].to_f,
      'edge' => { 'l1' => ed['l1'] == true, 'l2' => ed['l2'] == true, 'w1' => ed['w1'] == true, 'w2' => ed['w2'] == true }
    }
  end

  # размеры по осям: горизонтальная лежит, вертикальная стоит боком, фронтальная стоит лицом вперёд
  def self.custom_dims(c)
    case c['orient']
    when 'vertical' then [c['t'], c['w'], c['l']]
    when 'front' then [c['l'], c['t'], c['w']]
    else [c['l'], c['w'], c['t']]
    end
  end

  def self.custom_edge(c)
    e = c['edge'] || {}
    (e['l1'] ? c['l'] : 0) + (e['l2'] ? c['l'] : 0) + (e['w1'] ? c['w'] : 0) + (e['w2'] ? c['w'] : 0)
  end

  def self.append_custom(parts, p)
    z0 = p['kind'] == 'upper' ? p['hang'] : p['leg_h']
    (p['custom_parts'] || []).each do |c|
      dx, dy, dz = custom_dims(c)
      parts << {
        'name' => c['name'], 'mat' => c['mat'], 'x' => c['x'], 'y' => c['y'], 'z' => z0 + c['z'],
        'dx' => dx, 'dy' => dy, 'dz' => dz, 'kind' => 'panel', 'cut' => true, 'edge' => custom_edge(c),
        'anim' => [], 'grp' => 'Свои детали', 'cd' => [c['l'], c['w'], c['t']], 'rot' => nil, 'pts' => nil
      }
    end
    parts
  end
end
