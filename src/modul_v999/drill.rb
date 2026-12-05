# encoding: UTF-8
# Сверловка и сборка: отверстия под конфирматы / минификс / шканты / полкодержатели,
# роли деталей и порядок сборки. Работает для прямых модулей (rect).
module ModulV999
  ASM_MODES = %w[confirmat minifix mixed]
  ASM_NUM = { 'asm_edge' => 50.0, 'cam_edge' => 34.0, 'sys_edge' => 37.0, 'sys_step' => 32.0,
              'conf_d' => 7.0, 'conf_pre' => 5.0, 'dowel_d' => 8.0, 'cam_d' => 15.0, 'box_edge' => 40.0 }
  MAX_PITCH = 320.0

  HOLE_RU = {
    'conf' => 'Конфирмат: сквозное под головку', 'conf_pre' => 'Конфирмат: в торец',
    'mf_bolt' => 'Минификс: под стяжку в пласти', 'mf_bore' => 'Минификс: в торец под стяжку',
    'mf_cam' => 'Минификс: гнездо под эксцентрик', 'dowel_f' => 'Шкант: в пласти', 'dowel_e' => 'Шкант: в торце',
    'sys' => 'Система 32: под полкодержатель'
  }
  HOLE_EN = {
    'conf' => 'Confirmat: through hole for the head', 'conf_pre' => 'Confirmat: into the edge',
    'mf_bolt' => 'Minifix: bolt hole in the face', 'mf_bore' => 'Minifix: bolt bore in the edge',
    'mf_cam' => 'Minifix: cam housing', 'dowel_f' => 'Dowel: in the face', 'dowel_e' => 'Dowel: in the edge',
    'sys' => '32 system: shelf pin hole'
  }
  EDGE_RU = { 'u0' => 'торец слева', 'u1' => 'торец справа', 'v0' => 'кромка снизу', 'v1' => 'кромка сверху' }
  EDGE_EN = { 'u0' => 'left end', 'u1' => 'right end', 'v0' => 'bottom edge', 'v1' => 'top edge' }

  STEP_LABELS = {
    1 => ['Дно', 'Bottom panel'], 2 => ['Боковины', 'Side panels'], 3 => ['Перегородки и полки', 'Dividers and shelves'],
    4 => ['Царги и крышка', 'Rails and top'], 5 => ['Задняя стенка', 'Back panel'], 6 => ['Ножки и цоколь', 'Legs and plinth'],
    7 => ['Направляющие и ящики', 'Slides and drawers'], 8 => ['Фасады', 'Fronts'], 9 => ['Ручки', 'Handles'], 10 => ['Свои детали', 'Custom parts']
  }

  def self.asm_sanitize(q)
    q['asm'] = 'confirmat' unless ASM_MODES.include?(q['asm'])
    q['asm_dowel'] = (q['asm_dowel'] == true || q['asm_dowel'].to_s == 'true')
    q['asm_back'] = !(q['asm_back'] == false || q['asm_back'].to_s == 'false')
    ASM_NUM.each do |k, dv|
      v = q[k].to_f
      q[k] = v > 0 ? v : dv
    end
    q['asm_edge'] = [[q['asm_edge'], 10].max, 200].min
    q['cam_edge'] = [[q['cam_edge'], 20].max, 80].min
    q['sys_edge'] = [[q['sys_edge'], 10].max, 200].min
    q['sys_step'] = [[q['sys_step'], 16].max, 64].min
    q['box_edge'] = [[q['box_edge'], 10].max, 80].min
  end

  # роль и порядок сборки (по русским именам, до перевода)
  def self.asm_step(q)
    n = q['name'].to_s
    return 10 if q['grp'] == 'Свои детали'
    return 9 if q['kind'] == 'handle'
    return 6 if q['kind'] == 'leg' || n == 'Цоколь'
    return 7 if q['kind'] == 'slide' || q['grp'].to_s.start_with?('Ящик')
    return 8 if q['grp'] == 'Фасады'
    return 5 if n.start_with?('Задняя стенка')
    return 1 if n.start_with?('Дно')
    return 2 if n.start_with?('Боковина') || n.start_with?('Стенка')
    return 3 if n.start_with?('Полк') || n == 'Перегородка'
    return 4 if n.start_with?('Царга') || n.start_with?('Крышка')
    4
  end

  def self.sheet_axes(q)
    dims = [q['dx'], q['dy'], q['dz']]
    ord = [0, 1, 2].sort_by { |i| [dims[i].round(3), i] }
    { 'thin' => ord[0], 'w' => ord[1], 'l' => ord[2] }
  end

  def self.bbox(q)
    if q['pts'] && !q['pts'].empty?
      xs = q['pts'].map { |a| a[0] }; ys = q['pts'].map { |a| a[1] }
      [[xs.min, ys.min, q['z']], [xs.max - xs.min, ys.max - ys.min, q['dz']]]
    else
      [[q['x'], q['y'], q['z']], [q['dx'], q['dy'], q['dz']]]
    end
  end

  def self.mins(q)
    bbox(q)[0]
  end

  def self.dims3(q)
    bbox(q)[1]
  end

  def self.drill_candidate?(q, p)
    return false unless q['cut'] && q['mat'] == 'carcass' && (q['grp'] == 'Корпус' || q['grp'].to_s.start_with?('Ящик'))
    return false if q['rot'] || q['kind'] != 'panel'
    return false if p['shelf_mode'] == 'pins' && q['name'].start_with?('Полка') && !q['name'].start_with?('Полка под')
    true
  end

  # позиции крепежа вдоль стыка длиной span
  def self.fastener_positions(span, e)
    return [span / 2.0] if span < 2 * e + 60
    pos = [e, span - e]
    n = ((span - 2 * e) / MAX_PITCH).ceil - 1
    if n > 0
      st = (span - 2 * e) / (n + 1).to_f
      (1..n).each { |i| pos << e + st * i }
    end
    pos.sort
  end

  # тип детали для настроек: первое слово названия (Боковина, Дно, Полка, Царга ...)
  def self.ptype(q)
    q['name'].to_s.sub(/\AЯщик \d+: /, 'Ящик: ').split(/[\s(]/).first.to_s
  end

  # n позиций, равномерно между e и span-e
  def self.positions_n(span, e, n)
    return [span / 2.0] if n <= 1 || span - 2 * e < 10
    (0...n).map { |i| e + (span - 2.0 * e) * i / (n - 1) }
  end

  def self.drilling(p, parts)
    over = p['drill_over'].is_a?(Hash) ? p['drill_over'] : {}
    seen = {}
    cand = []
    parts.each_with_index { |q, i| cand << i if drill_candidate?(q, p) }
    holes = []
    joints = []
    cx = [0, 0, 0]
    cab = cand.select { |i| parts[i]['grp'] == 'Корпус' }
    unless cab.empty?
      3.times do |a|
        lo = cab.map { |i| mins(parts[i])[a] }.min
        hi = cab.map { |i| mins(parts[i])[a] + dims3(parts[i])[a] }.max
        cx[a] = (lo + hi) / 2.0
      end
    end
    ex = p['asm_edge']; mode = p['asm']
    cand.combination(2).each do |ia, ib|
      qa = parts[ia]; qb = parts[ib]
      next if qa['grp'] != qb['grp']
      boxj = qa['grp'] != 'Корпус'
      3.times do |ax|
        a_lo = mins(qa)[ax]; a_hi = a_lo + dims3(qa)[ax]
        b_lo = mins(qb)[ax]; b_hi = b_lo + dims3(qb)[ax]
        if (a_hi - b_lo).abs < 0.01
          pi_, qi_ = ia, ib      # P ниже Q по оси ax
        elsif (b_hi - a_lo).abs < 0.01
          pi_, qi_ = ib, ia
        else
          next
        end
        pp_ = parts[pi_]; qq_ = parts[qi_]
        others = [0, 1, 2] - [ax]
        ov = {}
        ok = true
        others.each do |o|
          lo = [mins(pp_)[o], mins(qq_)[o]].max
          hi = [mins(pp_)[o] + dims3(pp_)[o], mins(qq_)[o] + dims3(qq_)[o]].min
          if hi - lo < 0.5 then ok = false; break end
          ov[o] = [lo, hi]
        end
        next unless ok
        tp = sheet_axes(pp_)['thin']; tq = sheet_axes(qq_)['thin']
        next if (tp == ax) == (tq == ax)
        if tp == ax
          fi, ei, f_side, e_side = pi_, qi_, 'max', 'min'
        else
          fi, ei, f_side, e_side = qi_, pi_, 'min', 'max'
        end
        fq = parts[fi]; eq = parts[ei]
        ta = sheet_axes(eq)['thin']            # ось толщины торцевой детали
        bax = (others - [ta]).first
        next if bax.nil? || ov[bax].nil? || ov[ta].nil?
        c_a = (ov[ta][0] + ov[ta][1]) / 2.0
        span = ov[bax][1] - ov[bax][0]
        kf = ptype(fq); ke = ptype(eq)
        ov_ = over[kf] || over[ke] || {}
        n_set = ov_['n'].to_i
        e_set = ov_['e'].to_f
        e_use = e_set > 0 ? e_set : (boxj ? p['box_edge'] : ex)
        if n_set > 0
          pos = positions_n(span, e_use, [n_set, 12].min).map { |x| ov[bax][0] + x }
        else
          # по умолчанию: стык до 100 мм шириной, один конфирмат по центру; шире, два у краёв
          pos = positions_n(span, e_use, span <= 100.5 ? 1 : 2).map { |x| ov[bax][0] + x }
        end
        [kf, ke].uniq.each do |k|
          s = (seen[k] ||= { 'key' => k, 'joints' => 0, 'n_min' => 99, 'n_max' => 0, 'e_def' => (boxj ? p['box_edge'] : ex) })
          s['joints'] += 1; s['n_min'] = [s['n_min'], pos.size].min; s['n_max'] = [s['n_max'], pos.size].max
        end
        jm = boxj ? 'confirmat' : mode
        if mode == 'mixed' && !boxj
          jm = (eq['name'].start_with?('Полка') || eq['name'].start_with?('Перегородка')) ? 'minifix' : 'confirmat'
        end
        if jm == 'minifix' && !boxj
          elen = dims3(eq)[ax]
          jm = 'confirmat' if elen < p['cam_edge'] + 25 || dims3(eq)[bax] < 30
        end
        joints << { 'face' => fi, 'edge' => ei, 'mode' => jm, 'n' => pos.size }
        # торцевая кромка e в листе
        eax = sheet_axes(eq)
        e_edge = if ax == eax['l'] then (e_side == 'min' ? 'u0' : 'u1') else (e_side == 'min' ? 'v0' : 'v1') end
        # сторона пласти для эксцентрика: внутрь модуля
        pc = mins(eq)[ta] + dims3(eq)[ta] / 2.0
        cam_side = if (pc - cx[ta]).abs < 1.0
                     (eq['name'].start_with?('Крышка') ? 'max' : 'min')
                   else
                     pc < cx[ta] ? 'max' : 'min'
                   end
        cam_side = 'max' if eq['name'].start_with?('Крышка')
        add_face = lambda do |idx, side, gpos_a, gpos_b, type, d, depth, thru|
          q = parts[idx]; sa = sheet_axes(q)
          u = (sa['l'] == ta ? gpos_a : gpos_b) - mins(q)[sa['l']]
          v = (sa['w'] == ta ? gpos_a : gpos_b) - mins(q)[sa['w']]
          holes << { 'part' => idx, 'where' => 'face', 'side' => side, 'u' => u, 'v' => v, 'd' => d, 'depth' => depth, 'thru' => thru, 'type' => type, 'joint' => joints.size - 1, 'box' => boxj }
        end
        # координаты: ось ta -> c_a, ось bax -> pos
        pos.each do |gb|
          if jm == 'confirmat'
            add_face.(fi, (f_side == 'max' ? 'min' : 'max'), c_a, gb, 'conf', p['conf_d'], dims3(fq)[ax], true)
            holes << edge_hole(parts, ei, e_edge, gb, bax, 'conf_pre', p['conf_pre'], 45.0, joints.size - 1).merge('box' => boxj)
          else
            add_face.(fi, f_side, c_a, gb, 'mf_bolt', 8.0, 12.0, false)
            holes << edge_hole(parts, ei, e_edge, gb, bax, 'mf_bore', 8.0, p['cam_edge'] + 6, joints.size - 1)
            # эксцентрик в пласти торцевой детали: от торца на cam_edge
            q = eq; sa = sheet_axes(q)
            axpos = e_side == 'min' ? mins(q)[ax] + p['cam_edge'] : mins(q)[ax] + dims3(q)[ax] - p['cam_edge']
            u = (sa['l'] == ax ? axpos : gb) - mins(q)[sa['l']]
            v = (sa['w'] == ax ? axpos : gb) - mins(q)[sa['w']]
            holes << { 'part' => ei, 'where' => 'face', 'side' => cam_side, 'u' => u, 'v' => v, 'd' => p['cam_d'], 'depth' => 12.5, 'thru' => false, 'type' => 'mf_cam', 'joint' => joints.size - 1 }
          end
        end
        if p['asm_dowel'] && pos.size >= 2 && !boxj
          pos.each_cons(2) do |g1, g2|
            gm = (g1 + g2) / 2.0
            add_face.(fi, f_side, c_a, gm, 'dowel_f', p['dowel_d'], 10.0, false)
            holes << edge_hole(parts, ei, e_edge, gm, bax, 'dowel_e', p['dowel_d'], 20.0, joints.size - 1)
          end
        end
      end
    end

    # система 32 под полкодержатели
    pins = parts.count { |q| q['kind'] == 'pin' }
    if pins > 0
      mt = p['kind'] == 'lower' ? p['mtype'] : 'base'
      t = p['t']
      z0 = p['kind'] == 'upper' ? p['hang'] : p['leg_h']
      free = p['h'] - 2 * t
      st = p['sys_step']
      rws = [((free - 100) / st).floor + 1, 1].max
      zs = z0 + t + (free - (rws - 1) * st) / 2.0
      ycols = [p['sys_edge'], shelf_back(p) - p['sys_edge']]
      cand.each do |i|
        q = parts[i]
        next unless q['name'].start_with?('Боковина') && q['grp'] == 'Корпус'
        sa = sheet_axes(q)
        next unless sa['thin'] == 0
        side = (q['x'] < p['w'] / 2.0) ? 'max' : 'min'
        rws.times do |r|
          gz = zs + st * r
          ycols.each do |gy|
            u = (sa['l'] == 1 ? gy : gz) - mins(q)[sa['l']]
            v = (sa['w'] == 1 ? gy : gz) - mins(q)[sa['w']]
            holes << { 'part' => i, 'where' => 'face', 'side' => side, 'u' => u, 'v' => v, 'd' => 5.0, 'depth' => 12.0, 'thru' => false, 'type' => 'sys', 'joint' => -1 }
          end
        end
      end
    end
    holes.compact!
    { 'holes' => holes, 'joints' => joints, 'types' => seen.values.sort_by { |s| s['key'] } }
  end

  def self.edge_hole(parts, idx, edge, gpos, bax, type, d, depth, joint)
    q = parts[idx]; sa = sheet_axes(q)
    along = gpos - mins(q)[bax]
    { 'part' => idx, 'where' => 'edge', 'edge' => edge, 'u' => (edge[0] == 'v' ? along : 0), 'v' => (edge[0] == 'u' ? along : 0),
      'd' => d, 'depth' => depth, 'thru' => false, 'type' => type, 'joint' => joint }
  end

  # итог: листы деталей, сводка, количество крепежа
  def self.drill_result(p, parts)
    raw = drilling(p, parts)
    return nil unless raw
    holes = raw['holes']
    sheets = []
    by_part = holes.group_by { |h| h['part'] }
    by_part.keys.sort.each do |idx|
      q = parts[idx]; sa = sheet_axes(q)
      dm = dims3(q)
      ll = dm[sa['l']]; ww = dm[sa['w']]; tt = dm[sa['thin']]
      hs = by_part[idx]
      cnt = Hash.new(0)
      hs.each { |h| cnt[h['side']] += 1 if h['where'] == 'face' }
      primary = (cnt['min'] || 0) >= (cnt['max'] || 0) ? 'min' : 'max'
      out = hs.map do |h|
        o = { 'where' => h['where'], 'type' => h['type'], 'd' => h['d'].round(1), 'depth' => h['depth'].round(1), 'thru' => h['thru'],
              'u' => h['u'].round(1), 'v' => h['v'].round(1) }
        if h['where'] == 'face'
          o['face'] = (h['side'] == primary ? 'A' : 'B')
        else
          o['edge'] = h['edge']
        end
        o
      end
      out.sort_by! { |o| [o['where'], o['face'].to_s, o['edge'].to_s, o['v'], o['u']] }
      poly = nil
      if q['pts'] && !q['pts'].empty?
        mn = mins(q)
        poly = q['pts'].map { |a| [((sa['l'] == 0 ? a[0] : a[1]) - mn[sa['l']]).round(1), ((sa['w'] == 0 ? a[0] : a[1]) - mn[sa['w']]).round(1)] }
      end
      sheets << { 'name' => q['name'], 'L' => ll, 'W' => ww, 'T' => tt, 'holes' => out, 'poly' => poly }
    end
    # объединяем одинаковые листы (левая и правая боковина — разные, но одинаковые полки одним)
    sig = {}
    merged = []
    sheets.each do |s|
      bn = s['name'].sub(/\AЯщик \d+: /, 'Ящик: ')
      key = [bn, s['L'], s['W'], s['T'], s['holes'], s['poly']]
      dn = s['name'][/\AЯщик (\d+): /, 1]
      if sig[key]
        sig[key]['qty'] += 1
        sig[key]['nums'] << dn.to_i if dn
      else
        s['qty'] = 1
        s['nums'] = dn ? [dn.to_i] : []
        sig[key] = s
        merged << s
      end
    end
    counts = Hash.new(0)
    holes.each { |h| counts[h['type']] += 1; counts['box_conf'] += 1 if h['box'] && h['type'] == 'conf' }
    ov = p['drill_over'].is_a?(Hash) ? p['drill_over'] : {}
    types = raw['types'].map { |s| s.merge('n_set' => (ov[s['key']] || {})['n'].to_i, 'e_set' => (ov[s['key']] || {})['e'].to_f) }
    { 'sheets' => merged, 'counts' => counts, 'joints' => raw['joints'].size, 'types' => types }
  end

  def self.drill_totals(res)
    return {} unless res
    c = res['counts']
    { 'conf' => c['conf'], 'mf' => c['mf_cam'], 'dowel' => c['dowel_e'], 'sys' => c['sys'] }
  end
end
