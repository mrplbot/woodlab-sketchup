# encoding: UTF-8
module ModulV999
  SLIDE_H = 35
  BOTTOM_T = 3
  GROOVE = 8
  NARROW_FACADE = 140
  MIN_FH = 60

  # виды направляющих. gap: зазор от стенки шкафа до наружной стенки коробки на сторону,
  # side_t: толщина боковины коробки (0 = берётся толщина плиты), clear: зазор под дном до дна шкафа,
  # lens: стандартный ряд длин. Значения ориентировочные, сверь с каталогом своего производителя
  SLIDE_TYPES = {
    'ball'   => { 'label' => 'Шариковая телескопическая', 'short' => 'шариковые телескопические',
                  'gap' => 12.0, 'side_t' => 0, 'clear' => 4, 'lens' => [250, 300, 350, 400, 450, 500, 550], 'metal' => false, 'min_bh' => 60 },
    'roller' => { 'label' => 'Роликовая', 'short' => 'роликовые',
                  'gap' => 12.0, 'side_t' => 0, 'clear' => 4, 'lens' => [250, 300, 350, 400, 450, 500], 'metal' => false, 'min_bh' => 60 },
    'under'  => { 'label' => 'Скрытая (под дном, с доводчиком)', 'short' => 'скрытые с доводчиком',
                  'gap' => 21.0, 'side_t' => 0, 'clear' => 16, 'lens' => [270, 300, 350, 400, 450, 500, 550], 'metal' => false, 'min_bh' => 70 },
    'meta'   => { 'label' => 'Металлический ящик (Metabox)', 'short' => 'металлические ящики',
                  'gap' => 13.0, 'side_t' => 13, 'clear' => 6, 'lens' => [270, 300, 350, 400, 450, 500, 550], 'metal' => true, 'min_bh' => 80 }
  }
  LEG_D = 40
  LDSP_SHEET = 2800 * 2070 / 1_000_000.0
  HDF_SHEET = 2745 * 1700 / 1_000_000.0
  WASTE = 1.15

  PALETTE = {
    'stone'    => ['Светло-серый', '#d6d4ce'],
    'slate'    => ['Серо-зелёный', '#98a39d'],
    'white'    => ['Белый', '#f1f1ee'],
    'oak'      => ['Дуб светлый', '#cdbb9a'],
    'oakd'     => ['Дуб тёмный', '#8c7a66'],
    'walnut'   => ['Орех', '#6f5f52'],
    'beige'    => ['Бежевый', '#ddd5c4'],
    'grey'     => ['Серый', '#b4b7ba'],
    'graphite' => ['Графит', '#555a5f'],
    'sage'     => ['Шалфей', '#a6b2a3'],
    'navy'     => ['Тёмно-синий', '#566274'],
    'black'    => ['Чёрный', '#2b2b2b']
  }

  PALETTE_EN = {
    'stone' => 'Light grey', 'slate' => 'Grey-green', 'white' => 'White', 'oak' => 'Light oak', 'oakd' => 'Dark oak', 'walnut' => 'Walnut', 'beige' => 'Beige',
    'grey' => 'Grey', 'graphite' => 'Graphite', 'sage' => 'Sage', 'navy' => 'Navy', 'black' => 'Black'
  }
  SLIDE_EN = {
    'ball' => ['Ball-bearing telescopic', 'ball-bearing telescopic slides'],
    'roller' => ['Roller', 'roller slides'],
    'under' => ['Concealed (undermount, soft-close)', 'concealed soft-close slides'],
    'meta' => ['Metal drawer box (Metabox)', 'metal drawer boxes']
  }
  MTYPES = %w[base sink oven dw tall]

  # перевод строки: L(p, 'по-русски', 'in English')
  def self.L(p, ru, en)
    p && p['lang'] == 'en' ? en : ru
  end

  COMMON = {
    'w' => 500, 'h' => 720, 'd' => 500, 't' => 16, 'gap' => 4, 'ft' => 16,
    'shelves' => 1, 'shelf_mode' => 'fixed', 'back' => 'overlay', 'back_recess' => 10, 'edge_gap' => 2, 'shelf_depths' => [],
    'front' => 'none', 'door_mode' => '2',
    'drawer_set' => '1+2', 'box_h' => 150, 'drawer_fh' => [], 'drawer_bh' => [],
    'slide_type' => 'ball', 'drawer_reserve' => 20, 'slide_eq' => false,
    'lift_n' => 0, 'max_leaf' => 900,
    'lang' => 'ru', 'mtype' => 'base', 'niche_h' => 600, 'tall_split' => 1100, 'shelves_up' => 3, 'dw_sides' => true, 'corner' => 'none', 'blind' => 450, 'shape' => 'rect', 'w2' => 600, 'corner_hand' => 'L', 'diag_n' => 1, 'overlay' => 40, 'frame_back' => false, 'custom_parts' => [], 'drill_over' => {}, 'duo_corner' => 'B', 'spacer' => 50, 'frame_a' => false, 'frame_b' => false, 'duo_fa' => 'doors', 'duo_fb' => 'doors',
    'asm' => 'confirmat', 'asm_dowel' => false, 'asm_back' => true, 'asm_edge' => 50, 'cam_edge' => 34, 'sys_edge' => 37, 'sys_step' => 32, 'conf_d' => 7, 'conf_pre' => 5, 'dowel_d' => 8, 'cam_d' => 15, 'box_edge' => 40,
    'fedge' => '05', 'tray' => true, 'dryer' => false,
    'handle' => 'bar', 'handle_cc' => 128, 'handle_dir' => 'vertical', 'handle_pos' => 'auto',
    'c_carcass' => 'stone', 'c_facade' => 'slate',
    'm_carcass' => '', 'm_facade' => '', 'm_hdf' => ''
  }
  LOWER_DEFAULTS = COMMON.merge(
    'kind' => 'lower', 'rw' => 100, 'base' => 'legs', 'legs' => 4, 'leg_h' => 100, 'plinth_set' => 70
  )
  UPPER_DEFAULTS = COMMON.merge(
    'kind' => 'upper', 'w' => 600, 'd' => 300, 'shelves' => 2, 'front' => 'doors', 'hang' => 1400
  )

  NUM_KEYS = %w[w h d t gap ft rw leg_h plinth_set hang edge_gap back_recess handle_cc max_leaf box_h niche_h tall_split blind w2 overlay spacer]
  INT_KEYS = %w[shelves legs lift_n shelves_up diag_n]

  def self.normalize(data)
    kind = data['kind'] == 'upper' ? 'upper' : 'lower'
    q = (kind == 'upper' ? UPPER_DEFAULTS : LOWER_DEFAULTS).merge(data)
    NUM_KEYS.each { |k| q[k] = q[k].to_f if q.key?(k) }
    INT_KEYS.each { |k| q[k] = q[k].to_i if q.key?(k) }
    q['shelf_depths'] = Array(q['shelf_depths']).map { |x| x.to_f }
    q['drawer_fh'] = Array(q['drawer_fh']).map { |x| x.to_f }
    q['drawer_bh'] = Array(q['drawer_bh']).map { |x| x.to_f }
    q['slide_eq'] = (q['slide_eq'] == true || q['slide_eq'].to_s == 'true')
    q['drawer_reserve'] = q['drawer_reserve'].to_f
    q['slide_type'] = 'ball' unless SLIDE_TYPES.key?(q['slide_type'])
    q['fedge'] = '05' unless %w[none 05 2].include?(q['fedge'].to_s)
    q['fedge'] = q['fedge'].to_s
    q['tray'] = !(q['tray'] == false || q['tray'].to_s == 'false')
    q['dryer'] = (q['dryer'] == true || q['dryer'].to_s == 'true')
    q['kind'] = kind
    q['lang'] = q['lang'] == 'en' ? 'en' : 'ru'
    q['mtype'] = 'base' unless kind == 'lower' && MTYPES.include?(q['mtype'])
    q['custom_parts'] = Array(q['custom_parts']).map { |c| clean_custom(c) }.compact
    dov = {}
    (q['drill_over'].is_a?(Hash) ? q['drill_over'] : {}).each do |k, v|
      next unless v.is_a?(Hash)
      n = v['n'].to_i; e = v['e'].to_f
      n = [[n, 0].max, 12].min; e = [[e, 0.0].max, 200.0].min
      dov[k.to_s] = { 'n' => n, 'e' => e } if n > 0 || e > 0
    end
    q['drill_over'] = dov
    q['shape'] = 'l90' if q['shape'] == 'duo'
    q['shape'] = 'rect' unless %w[rect l90 d45].include?(q['shape'])
    q['shape'] = 'rect' unless q['mtype'] == 'base' && (q['shape'] == 'l90' || %w[none doors].include?(q['front']))
    q['duo_corner'] = 'B' unless %w[A B].include?(q['duo_corner'])
    q['spacer'] = [[q['spacer'].to_f, 0].max, 100].min
    %w[duo_fa duo_fb].each { |k| q[k] = 'doors' unless %w[none doors drawers].include?(q[k]) }
    q['corner'] = 'none' if q['shape'] != 'rect'
    q['corner_hand'] = 'L' unless %w[L R].include?(q['corner_hand'])
    q['diag_n'] = 1 unless [1, 2].include?(q['diag_n'])
    q['overlay'] = [[q['overlay'], 40].max, 100].min
    q['frame_back'] = (q['frame_back'] == true || q['frame_back'].to_s == 'true')
    q['frame_a'] = (q['frame_a'] == true || q['frame_a'].to_s == 'true')
    q['frame_b'] = (q['frame_b'] == true || q['frame_b'].to_s == 'true')
    q['handle_dir'] = 'vertical' unless %w[vertical horizontal].include?(q['handle_dir'])
    q['handle_pos'] = 'auto' unless %w[auto top mid bottom].include?(q['handle_pos'])
    q['corner'] = 'none' unless %w[left right].include?(q['corner'])
    q['corner'] = 'none' unless q['mtype'] == 'base' && %w[none doors].include?(q['front'])
    if q['corner'] != 'none'
      q['blind'] = [[q['blind'].to_f, 100].max, [q['w'] - 250, 100].max].min
      q['door_mode'] = (q['corner'] == 'left' ? '1L' : '1R') if q['door_mode'] == '2' && q['w'] - q['blind'] <= 450
    end
    q['tpl_id'] = q['tpl_id'].to_s
    if q['tpl_id'] != '' && q['tpl_id'] != '__work' && !q['tpl_inline'].is_a?(Hash) && respond_to?(:tpl_get)
      tt = tpl_get(q['tpl_id'])
      q['tpl_inline'] = tt if tt
    end
    if q['tpl_id'] != ''
      inl = q['tpl_inline']
      plug = inl.is_a?(Hash) && %w[plugin saved].include?(inl['fronts']) && !inl['fixed']
      q['shape'] = 'rect'; q['shelves'] = 0; q['corner'] = 'none'; q['back'] = 'hdf'
      unless plug
        q['front'] = 'none'; q['mtype'] = 'base'
      end
    end
    asm_sanitize(q)
    q['dw_sides'] = !(q['dw_sides'] == false || q['dw_sides'].to_s == 'false')
    case q['mtype']
    when 'dw' then q['front'] = 'dw' unless q['front'] == 'none'
    when 'sink', 'tall' then q['front'] = 'doors' if %w[drawers dw lift fold].include?(q['front'])
    when 'oven' then q['front'] = 'none' if %w[dw lift fold].include?(q['front'])
    else q['front'] = 'none' if q['front'] == 'dw'
    end
    q
  end

  def self.door_modes_for(w)
    w > 400 ? ['2', '1L', '1R'] : ['1L', '1R']
  end

  def self.lift_count(p)
    n = p['lift_n'].to_i
    return n if n > 0
    [(p['w'] / p['max_leaf'].to_f).ceil, 1].max
  end

  # высота коробки по умолчанию для фасада высотой fh
  def self.auto_bh(fh)
    [[((fh - 40) / 10.0).floor * 10, MIN_FH].max, 300].min.to_f
  end

  # заданная высота коробки, если она помещается за фасад, иначе автоматическая
  def self.eff_bh(fh, want)
    want.to_f > 0 && want.to_f <= fh - 20 ? want.to_f : auto_bh(fh)
  end

  # набор ящиков: массив { fh: высота фасада, bh: высота коробки }
  def self.drawer_layout(p)
    h = p['h']; gap = p['gap']; eg = p['edge_gap']; big = p['box_h']
    case p['drawer_set']
    when 'custom'
      fhs = p['drawer_fh'] || []
      fhs.each_with_index.map { |fh, i| { 'fh' => fh, 'bh' => eff_bh(fh, (p['drawer_bh'] || [])[i]) } }
    when '5'
      fh = (h - 2 * eg - 4 * gap) / 5.0
      Array.new(5) { { 'fh' => fh, 'bh' => 100.0 } }
    when '2'
      fh = (h - 2 * eg - gap) / 2.0
      Array.new(2) { { 'fh' => fh, 'bh' => big } }
    else
      rest = (h - 2 * eg - 2 * gap - NARROW_FACADE) / 2.0
      [{ 'fh' => NARROW_FACADE.to_f, 'bh' => 100.0 },
       { 'fh' => rest, 'bh' => big },
       { 'fh' => rest, 'bh' => big }]
    end
  end

  # глубина ящика (боковины): глубина модуля минус запас сзади
  def self.box_depth(p)
    p['d'] - p['drawer_reserve']
  end

  # длина направляющей: ближайшая стандартная не длиннее ящика или равная глубине ящика
  def self.slide_length(p)
    bd = box_depth(p)
    return bd if p['slide_eq']
    ok = SLIDE_TYPES[p['slide_type']]['lens'].select { |l| l <= bd + 0.01 }
    ok.empty? ? nil : ok.last.to_f
  end

  # задний край полок: у накладной стенки это задняя плоскость корпуса, у стенки в паз она отступает
  # на утопление и толщину ДВП. Полка прижата к задней стенке, укорачивается со стороны фасада
  def self.shelf_back(p)
    p['back'] == 'groove' ? p['d'] - p['back_recess'] - BOTTOM_T : p['d']
  end

  # предельная глубина полки
  def self.shelf_limit(p)
    shelf_back(p)
  end

  # глубина полки номер idx (с нуля): 0 или не задано = автоматически по предельной
  def self.shelf_depth(p, idx)
    want = (p['shelf_depths'] || [])[idx].to_f
    want = shelf_limit(p) if want <= 0
    [want, shelf_limit(p)].min
  end

  # ---------- генерация деталей (единый источник для превью, 3D и списка) ----------
  def self.generate(p)
    return generate_template(p) if p['tpl_id'].to_s != ''
    return append_custom(generate_corner(p), p) if corner_shape(p) != 'rect'
    append_custom(generate_rect(p), p)
  end

  def self.generate_rect(p)
    parts = []
    kind = p['kind']
    mt = kind == 'lower' ? p['mtype'] : 'base'
    w = p['w']; h = p['h']; d = p['d']; t = p['t']
    gap = p['gap']; eg = p['edge_gap']; ft = p['ft']
    dws = (mt != 'dw' || p['dw_sides'])
    inner_w = dws ? w - 2 * t : w
    ix = dws ? t : 0
    front = p['front']
    back = p['back']
    z0 = kind == 'upper' ? p['hang'] : p['leg_h']
    rw = p['rw']

    add = lambda do |name, mat, x, y, z, dx, dy, dz, o = nil|
      o ||= {}
      parts << {
        'name' => name, 'mat' => mat, 'x' => x, 'y' => y, 'z' => z,
        'dx' => dx, 'dy' => dy, 'dz' => dz,
        'kind' => (o['kind'] || 'panel'),
        'cut' => (o.key?('cut') ? o['cut'] : true),
        'edge' => (o['edge'] || 0), 'anim' => (o['anim'] || []),
        'grp' => (o['grp'] || 'Корпус'), 'cd' => o['cd']
      }
    end
    hw = { 'kind' => 'handle', 'cut' => false, 'grp' => 'Фурнитура' }

    # корпус
    inner_bottom = z0 + t
    if kind == 'lower'
      if mt == 'dw'
        if dws
          add.('Боковина левая', 'carcass', 0, 0, z0, t, d, h, { 'edge' => h })
          add.('Боковина правая', 'carcass', w - t, 0, z0, t, d, h, { 'edge' => h })
        end
        inner_bottom = z0
      else
        add.('Боковина левая', 'carcass', 0, 0, z0 + t, t, d, h - t, { 'edge' => h - t })
        add.('Боковина правая', 'carcass', w - t, 0, z0 + t, t, d, h - t, { 'edge' => h - t })
        add.('Дно', 'carcass', 0, 0, z0, w, d, t, { 'edge' => w })
      end
      case mt
      when 'base'
        add.('Царга передняя', 'carcass', t, 0, z0 + h - t, inner_w, rw, t)
        add.('Царга задняя', 'carcass', t, d - rw, z0 + h - t, inner_w, rw, t)
      when 'sink'
        # царги стоят вертикально, на ребре, под столешницей
        add.('Царга передняя', 'carcass', ix, 0, z0 + h - rw, inner_w, t, rw)
        add.('Царга задняя', 'carcass', ix, d - t, z0 + h - rw, inner_w, t, rw)
      when 'oven', 'dw'
        add.('Царга задняя', 'carcass', ix, d - t, z0 + h - rw, inner_w, t, rw)
      when 'tall'
        add.('Крышка', 'carcass', t, 0, z0 + h - t, inner_w, d, t, { 'edge' => inner_w })
      end
    else
      # у верхнего боковины задают габарит, дно/крышка/полки вставлены между ними
      add.('Боковина левая', 'carcass', 0, 0, z0, t, d, h, { 'edge' => h })
      add.('Боковина правая', 'carcass', w - t, 0, z0, t, d, h, { 'edge' => h })
      add.('Дно', 'carcass', t, 0, z0, inner_w, d, t, { 'edge' => inner_w })
      add.('Крышка', 'carcass', t, 0, z0 + h - t, inner_w, d, t, { 'edge' => inner_w })
    end
    inner_top = z0 + h - t

    # задняя стенка ДВП
    if back == 'open' && kind == 'lower' && mt == 'base'
      # открытый каркас (под мойку): задней стенки нет, внизу задняя царга
      add.('Царга задняя (низ)', 'carcass', t, d - rw, z0 + t, inner_w, rw, t)
    end
    if mt != 'dw'
      if back == 'overlay'
        add.('Задняя стенка ДВП', 'hdf', 0, d, z0, w, BOTTOM_T, h)
      elsif back == 'groove'
        # в модели стенка лежит в проёме, а в списке деталей указан размер с заходом в паз
        add.('Задняя стенка ДВП', 'hdf', t, d - p['back_recess'] - BOTTOM_T, inner_bottom,
             inner_w, BOTTOM_T, inner_top - inner_bottom,
             { 'cd' => [inner_w + 2 * GROOVE, h - 2 * t + 2 * GROOVE, BOTTOM_T] })
      end
    end

    # полки
    put_shelves = lambda do |count, zlo, zhi, first_no|
      step = (zhi - zlo) / (count + 1).to_f
      sb = shelf_back(p)
      (1..count).each do |i|
        sd = shelf_depth(p, first_no + i - 2)
        sy = sb - sd
        zz = zlo + step * i - t / 2.0
        add.("Полка #{first_no + i - 1}", 'carcass', t, sy, zz, inner_w, sd, t, { 'edge' => inner_w })
        next unless p['shelf_mode'] == 'pins'
        [sy + p['sys_edge'], sy + sd - p['sys_edge']].each do |py|
          add.('Полкодержатель', 'metal', t, py, zz - 5, 8, 5, 5, { 'kind' => 'pin', 'cut' => false, 'grp' => 'Фурнитура' })
          add.('Полкодержатель', 'metal', w - t - 8, py, zz - 5, 8, 5, 5, { 'kind' => 'pin', 'cut' => false, 'grp' => 'Фурнитура' })
        end
      end
    end
    nsh = p['shelves'].to_i
    split_z = nil
    if mt == 'tall' && p['tall_split'] > 0 && p['tall_split'] < h - 2 * t
      split_z = z0 + p['tall_split']
      add.('Перегородка', 'carcass', t, 0, split_z - t / 2.0, inner_w, d, t, { 'edge' => inner_w })
    end
    if mt == 'base' && nsh > 0 && front != 'drawers'
      put_shelves.call(nsh, inner_bottom, inner_top, 1)
    elsif kind == 'upper' && nsh > 0
      put_shelves.call(nsh, inner_bottom, inner_top, 1)
    elsif mt == 'tall'
      if split_z
        put_shelves.call(nsh, inner_bottom, split_z - t / 2.0, 1) if nsh > 0
        up = p['shelves_up'].to_i
        put_shelves.call(up, split_z + t / 2.0, inner_top, nsh + 1) if up > 0
      elsif nsh > 0
        put_shelves.call(nsh, inner_bottom, inner_top, 1)
      end
    end

    # полка под духовку и границы зоны фасада
    fz_bot = z0 + eg
    fz_top = z0 + h - eg
    if mt == 'oven'
      zs = z0 + h - p['niche_h']
      sd = shelf_limit(p)
      add.('Полка под духовку', 'carcass', t, shelf_back(p) - sd, zs - t, inner_w, sd, t, { 'edge' => inner_w })
      fz_top = zs - gap / 2.0
    end

    # ножки или цоколь
    if kind == 'lower'
      lh = p['leg_h']
      if p['base'] == 'plinth'
        add.('Цоколь', 'facade', 0, p['plinth_set'], 0, w, ft, lh, { 'edge' => w, 'grp' => 'Фасады' })
      elsif p['legs'].to_i > 0
        nl = p['legs'].to_i
        off = 40
        pts = []
        [off, w - off].each { |x| [off, d - off].each { |y| pts << [x, y] } }
        if nl > 4
          (nl - 4).times { |i| pts << [w * (i + 1) / (nl - 3).to_f, off] }
        end
        pts.first(nl).each_with_index do |(x, y), i|
          add.("Ножка #{i + 1}", 'metal', x - LEG_D / 2.0, y - LEG_D / 2.0, 0, LEG_D, LEG_D, lh,
               { 'kind' => 'leg', 'cut' => false, 'grp' => 'Фурнитура' })
        end
      end
    end

    # ручки
    hlen = p['handle_cc'] + 32
    bar = p['handle'] == 'bar'
    h_horiz = lambda do |cx, zc, anim|
      add.('Ручка', 'metal', cx - hlen / 2.0, -ft - 14, zc, hlen, 14, 10, hw.merge('anim' => anim)) if bar
    end

    corner = (p['corner'] != 'none' && mt == 'base' && front == 'doors') ? p['corner'] : 'none'
    bz = corner == 'none' ? 0 : p['blind']
    ox = corner == 'left' ? bz : 0
    ow = w - bz

    # ряд дверей: zb низ, dh высота, sfx добавка к имени, handle_top ручка у верхнего края
    door_row = lambda do |zb, dh, sfx, handle_top|
      dw2 = (ow - 2 * eg - gap) / 2.0
      defs =
        case p['door_mode']
        when '2' then [["Дверь левая (петли слева)#{sfx}", ox + eg, dw2, 'L'], ["Дверь правая (петли справа)#{sfx}", ox + eg + dw2 + gap, dw2, 'R']]
        when '1R' then [["Дверь (петли справа)#{sfx}", ox + eg, ow - 2 * eg, 'R']]
        else [["Дверь (петли слева)#{sfx}", ox + eg, ow - 2 * eg, 'L']]
        end
      defs.each do |nm, x, dw, hinge|
        hx = hinge == 'L' ? x : x + dw
        anim = [{ 't' => 'rz', 'px' => hx, 'py' => 0, 'sign' => (hinge == 'L' ? -1 : 1) }]
        add.(nm, 'facade', x, -ft, zb, dw, ft, dh, { 'edge' => 2 * (dw + dh), 'anim' => anim, 'grp' => 'Фасады' })
        next unless bar
        if handle_top == :horiz
          h_horiz.call(x + dw / 2.0, zb + dh / 2.0 - 5, anim)
          next
        end
        mode = p['handle_pos']
        if mode == 'auto'
          mode = case handle_top when true then 'top' when :mid then 'mid' else 'bottom' end
        end
        if p['handle_dir'] == 'horizontal'
          hl = [hlen, dw - 20].min
          zc = case mode
               when 'top' then zb + dh - 35
               when 'mid' then zb + dh / 2.0
               else zb + 35
               end
          add.('Ручка', 'metal', x + dw / 2.0 - hl / 2.0, -ft - 14, zc - 5, hl, 14, 10, hw.merge('anim' => anim))
          next
        end
        hv = [hlen, dh - 100].min
        hxp = hinge == 'L' ? x + dw - 40 : x + 30
        hz = case mode
             when 'top' then zb + dh - 50 - hv
             when 'mid' then zb + dh / 2.0 - hv / 2.0
             else zb + 50
             end
        add.('Ручка', 'metal', hxp, -ft - 14, hz, 10, 14, hv, hw.merge('anim' => anim))
      end
    end

    zb = z0 + eg
    dh = h - 2 * eg
    if corner != 'none'
      bx = corner == 'left' ? eg : w - bz + gap / 2.0
      add.('Глухая панель', 'facade', bx, -ft, zb, bz - eg - gap / 2.0, ft, dh,
           { 'edge' => 2 * (bz - eg - gap / 2.0 + dh), 'grp' => 'Фасады' })
    end
    case front
    when 'doors'
      if mt == 'tall' && split_z
        low_h = split_z - gap / 2.0 - zb
        door_row.call(zb, low_h, ', низ', true)
        up_b = split_z + gap / 2.0
        door_row.call(up_b, z0 + h - eg - up_b, ', верх', false)
      elsif mt == 'oven'
        door_row.call(fz_bot, fz_top - fz_bot, '', :horiz)
      elsif mt == 'tall'
        door_row.call(zb, dh, '', :mid)
      else
        door_row.call(zb, dh, '', kind == 'lower')
      end
    when 'dw'
      anim = [{ 't' => 'rx', 'py' => 0, 'pz' => zb, 'sign' => -1, 'k' => 1.4 }]
      add.('Фасад посудомойки', 'facade', eg, -ft, zb, w - 2 * eg, ft, dh,
           { 'edge' => 2 * (w - 2 * eg + dh), 'anim' => anim, 'grp' => 'Фасады' })
      h_horiz.call(w / 2.0, zb + dh - 30, anim)
    when 'drawers'
      layout = mt == 'oven' ? [{ 'fh' => fz_top - fz_bot, 'bh' => oven_box_h(p) }] : drawer_layout(p)
      st = SLIDE_TYPES[p['slide_type']]
      sl = slide_length(p) || box_depth(p)
      bd = box_depth(p)
      gs = st['gap']
      side_t = st['side_t'] > 0 ? st['side_t'].to_f : t
      fac_w = w - 2 * eg
      box_x = t + gs
      box_w = inner_w - 2 * gs
      z_top = fz_top
      layout.each_with_index do |l, i|
        n = i + 1
        fh = l['fh']; bh = l['bh']
        z_bot = z_top - fh
        grp = "Ящик #{n}"
        anim = [{ 't' => 'ty', 'dist' => -sl * 0.85 }]
        add.("Фасад ящика #{n}", 'facade', eg, -ft, z_bot, fac_w, ft, fh,
             { 'edge' => 2 * (fac_w + fh), 'anim' => anim, 'grp' => 'Фасады' })
        h_horiz.call(w / 2.0, z_bot + fh / 2.0 - 5, anim)
        # дно ДВП накладывается снизу на торцы стенок, поэтому коробка приподнята на толщину ДВП и зазор
        box_z = [z_bot + 10, z0 + t + BOTTOM_T + st['clear']].max
        # боковины на всю глубину ящика, передняя и задняя стенки стоят между боковинами
        if st['metal']
          add.("#{grp}: боковина металл левая", 'metal', box_x, 0, box_z, side_t, bd, bh,
               { 'kind' => 'slide', 'cut' => false, 'anim' => anim, 'grp' => 'Фурнитура' })
          add.("#{grp}: боковина металл правая", 'metal', box_x + box_w - side_t, 0, box_z, side_t, bd, bh,
               { 'kind' => 'slide', 'cut' => false, 'anim' => anim, 'grp' => 'Фурнитура' })
        else
          add.("#{grp}: бок левый", 'carcass', box_x, 0, box_z, side_t, bd, bh, { 'anim' => anim, 'grp' => grp, 'edge' => bd })
          add.("#{grp}: бок правый", 'carcass', box_x + box_w - side_t, 0, box_z, side_t, bd, bh, { 'anim' => anim, 'grp' => grp, 'edge' => bd })
        end
        add.("#{grp}: перед", 'carcass', box_x + side_t, 0, box_z, box_w - 2 * side_t, t, bh,
             { 'anim' => anim, 'grp' => grp, 'edge' => box_w - 2 * side_t })
        add.("#{grp}: зад", 'carcass', box_x + side_t, bd - t, box_z, box_w - 2 * side_t, t, bh,
             { 'anim' => anim, 'grp' => grp, 'edge' => box_w - 2 * side_t })
        add.("#{grp}: дно ДВП (накладное)", 'hdf', box_x, 0, box_z - BOTTOM_T, box_w, bd, BOTTOM_T,
             { 'anim' => anim, 'grp' => grp })
        # направляющие: у скрытых под дном, у остальных на боковой стенке
        if st['metal']
          # у металлического ящика направляющая спрятана в боковине, показываем только рельс на стенке шкафа
          add.("#{grp}: направляющая левая", 'metal', t, 0, box_z + 4, gs, sl, 10, { 'kind' => 'slide', 'cut' => false, 'grp' => 'Фурнитура' })
          add.("#{grp}: направляющая правая", 'metal', w - t - gs, 0, box_z + 4, gs, sl, 10, { 'kind' => 'slide', 'cut' => false, 'grp' => 'Фурнитура' })
        elsif p['slide_type'] == 'under'
          add.("#{grp}: направляющая левая", 'metal', t + gs - 4, 0, box_z - BOTTOM_T - 12, 14, sl, 12, { 'kind' => 'slide', 'cut' => false, 'grp' => 'Фурнитура' })
          add.("#{grp}: направляющая правая", 'metal', w - t - gs - 10, 0, box_z - BOTTOM_T - 12, 14, sl, 12, { 'kind' => 'slide', 'cut' => false, 'grp' => 'Фурнитура' })
        else
          zs2 = box_z + [[bh * 0.2, 10].min, 0].max
          add.("#{grp}: направляющая левая", 'metal', t, 0, zs2, gs, sl, SLIDE_H, { 'kind' => 'slide', 'cut' => false, 'grp' => 'Фурнитура' })
          add.("#{grp}: направляющая правая", 'metal', w - t - gs, 0, zs2, gs, sl, SLIDE_H, { 'kind' => 'slide', 'cut' => false, 'grp' => 'Фурнитура' })
        end
        z_top = z_bot - gap
      end
    when 'lift'
      # до 400 мм высоты одна створка, выше 400 мм две одинаковые створки одна над другой
      n = lift_count(p)
      rows = h <= 400 ? 1 : 2
      lw = (w - 2 * eg - (n - 1) * gap) / n.to_f
      sh = (dh - (rows - 1) * gap) / rows.to_f
      rows.times do |rr|
        zt = zb + dh - rr * (sh + gap)
        zbot = zt - sh
        n.times do |i|
          x = eg + i * (lw + gap)
          anim = [{ 't' => 'rx', 'py' => 0, 'pz' => zt, 'sign' => 1 }]
          label = rows == 1 ? "Подъёмный фасад #{i + 1}" : "Подъёмный фасад #{i + 1} (#{rr == 0 ? 'верх' : 'низ'})"
          add.(label, 'facade', x, -ft, zbot, lw, ft, sh,
               { 'edge' => 2 * (lw + sh), 'anim' => anim, 'grp' => 'Фасады' })
          h_horiz.call(x + lw / 2.0, zbot + 25, anim)
        end
      end
    when 'fold'
      # две секции, соединённые петлёй, складываются и поднимаются вместе
      n = lift_count(p)
      lw = (w - 2 * eg - (n - 1) * gap) / n.to_f
      sh = (dh - gap) / 2.0
      n.times do |i|
        x = eg + i * (lw + gap)
        up_anim = [{ 't' => 'rx', 'py' => 0, 'pz' => zb + dh, 'sign' => 1, 'k' => 1.35 }]
        fold_line = zb + sh + gap / 2.0
        low_anim = [{ 't' => 'rx', 'py' => 0, 'pz' => fold_line, 'sign' => -1, 'k' => 3.05 }] + up_anim
        add.("Складной фасад #{i + 1}: верхняя секция", 'facade', x, -ft, zb + sh + gap, lw, ft, sh,
             { 'edge' => 2 * (lw + sh), 'anim' => up_anim, 'grp' => 'Фасады' })
        add.("Складной фасад #{i + 1}: нижняя секция", 'facade', x, -ft, zb, lw, ft, sh,
             { 'edge' => 2 * (lw + sh), 'anim' => low_anim, 'grp' => 'Фасады' })
        h_horiz.call(x + lw / 2.0, zb + 25, low_anim)
      end
    end
    parts
  end

  # высота коробки ящика под духовкой: ограничена полкой ниши
  def self.oven_box_h(p)
    st = SLIDE_TYPES[p['slide_type']]
    fh = p['h'] - p['niche_h'] - p['edge_gap'] - p['gap'] / 2.0
    room = p['h'] - p['niche_h'] - p['t'] - (p['t'] + BOTTOM_T + st['clear']) - 2
    [eff_bh(fh, 0), (room / 10.0).floor * 10].min.to_f
  end

  # ---------- перевод названий деталей ----------
  EN_PARTS = [
    [/\AБоковина левая\z/, 'Left side'], [/\AБоковина правая\z/, 'Right side'], [/\AДно\z/, 'Bottom'],
    [/\AКрышка\z/, 'Top'], [/\AЦарга передняя\z/, 'Front rail'], [/\AЦарга задняя\z/, 'Rear rail'],
    [/\AЗадняя стенка ДВП\z/, 'Back panel (HDF)'], [/\AПолка под духовку\z/, 'Oven shelf'], [/\AПерегородка\z/, 'Divider'],
    [/\AПолка (\d+)\z/, 'Shelf \1'], [/\AПолкодержатель\z/, 'Shelf pin'], [/\AЦоколь\z/, 'Plinth'],
    [/\AНожка (\d+)\z/, 'Leg \1'], [/\AРучка\z/, 'Handle'], [/\AФасад посудомойки\z/, 'Dishwasher front'], [/\AГлухая панель\z/, 'Blind panel'],
    [/\AДно \(крыло ([AB])\)\z/, 'Bottom (wing \1)'], [/\AКрышка \(крыло ([AB])\)\z/, 'Top (wing \1)'],
    [/\AПолка (\d+) \(крыло ([AB])\)\z/, 'Shelf \1 (wing \2)'], [/\AСтенка крыла ([AB])\z/, 'Wall panel \1'],
    [/\AДно \(угол 45°\)\z/, 'Bottom (45° corner)'], [/\AКрышка \(угол 45°\)\z/, 'Top (45° corner)'],
    [/\AПолка (\d+) \(угол 45°\)\z/, 'Shelf \1 (45° corner)'],
    [/\AДверь крыла A \(петли слева\)\z/, 'Door, wing A (hinges left)'],
    [/\AДверь крыла B \(петли у фасада\)\z/, 'Door, wing B (hinges at the front)'],
    [/\AДверь диагональная \(петли слева\)\z/, 'Diagonal door (hinges left)'],
    [/\AДверь диагональная \(петли справа\)\z/, 'Diagonal door (hinges right)'],
    [/\AДверь диагональная левая \(петли слева\)\z/, 'Diagonal door, left leaf (hinges left)'],
    [/\AДверь диагональная правая \(петли справа\)\z/, 'Diagonal door, right leaf (hinges right)'],
    [/\AДверь крыла A \(книжка, петли слева\)\z/, 'Door, wing A (bi-fold, hinges left)'],
    [/\AСтворка крыла B \(книжка\)\z/, 'Leaf, wing B (bi-fold)'],
    [/\AДверь крыла B \(книжка, петли у фасада\)\z/, 'Door, wing B (bi-fold, hinges at the front)'],
    [/\AСтворка крыла A \(книжка\)\z/, 'Leaf, wing A (bi-fold)'],
    [/\AГлухая панель крыла ([AB])\z/, 'Blind panel, wing \1'],
    [/\AПланка фасадная \(крыло ([AB])\)\z/, 'Facade filler strip (wing \1)'],
    [/\AЦарга задняя ([AB]) \(верх\)\z/, 'Rear rail \1 (top)'], [/\AЦарга задняя ([AB]) \(низ\)\z/, 'Rear rail \1 (bottom)'],
    [/\AСтойка угловая ([AB])\z/, 'Corner post \1'],
    [/\AБоковина\z/, 'Side'],
    [/\AФальш-планка\z/, 'False strip'],
    [/\AДверь левая \(петли слева\)(.*)\z/, 'Left door (hinges left)\1'],
    [/\AДверь правая \(петли справа\)(.*)\z/, 'Right door (hinges right)\1'],
    [/\AДверь \(петли слева\)(.*)\z/, 'Door (hinges left)\1'],
    [/\AДверь \(петли справа\)(.*)\z/, 'Door (hinges right)\1'],
    [/\AФасад ящика (\d+)\z/, 'Drawer front \1'],
    [/\AПодъёмный фасад (\d+) \(верх\)\z/, 'Lift-up front \1 (top)'],
    [/\AПодъёмный фасад (\d+) \(низ\)\z/, 'Lift-up front \1 (bottom)'],
    [/\AПодъёмный фасад (\d+)\z/, 'Lift-up front \1'],
    [/\AСкладной фасад (\d+): верхняя секция\z/, 'Fold front \1: upper section'],
    [/\AСкладной фасад (\d+): нижняя секция\z/, 'Fold front \1: lower section'],
    [/\AЯщик (\d+): (.*)\z/, nil]
  ]
  EN_DRAWER = {
    'бок левый' => 'left side', 'бок правый' => 'right side', 'перед' => 'front', 'зад' => 'back',
    'дно ДВП (накладное)' => 'bottom (HDF, overlay)', 'боковина металл левая' => 'left metal side',
    'боковина металл правая' => 'right metal side', 'направляющая левая' => 'left slide', 'направляющая правая' => 'right slide'
  }
  EN_GRP = { 'Свои детали' => 'Custom parts', 'Корпус' => 'Carcass', 'Фасады' => 'Fronts', 'Фурнитура' => 'Hardware' }

  def self.trname(p, s)
    return s unless p['lang'] == 'en'
    s = s.to_s
    s = s.sub(', низ', ', lower').sub(', верх', ', upper')
    EN_PARTS.each do |re, rep|
      next unless s =~ re
      if rep.nil?
        n = Regexp.last_match(1); sub = Regexp.last_match(2)
        return "Drawer #{n}: #{EN_DRAWER[sub] || sub}"
      end
      return s.sub(re, rep)
    end
    s.sub(/\AЯщик (\d+)\z/, 'Drawer \1')
  end

  def self.trgrp(p, g)
    return g unless p['lang'] == 'en'
    EN_GRP[g] || g.to_s.sub(/\AЯщик (\d+)\z/, 'Drawer \1')
  end

  # ---------- анализ: ошибки, предупреждения, список деталей, фурнитура ----------
  def self.analyze(p)
    errors = []
    warnings = []
    kind = p['kind']; front = p['front']
    mt = kind == 'lower' ? p['mtype'] : 'base'
    w = p['w']; h = p['h']; d = p['d']; t = p['t']; gap = p['gap']; eg = p['edge_gap']
    dws = (mt != 'dw' || p['dw_sides'])
    inner_w = dws ? w - 2 * t : w
    nsh = p['shelves'].to_i
    l = ->(ru, en) { L(p, ru, en) }

    errors << l.('Толщина плиты должна быть больше нуля', 'Panel thickness must be greater than zero') if t <= 0
    errors << l.('Ширина слишком мала', 'Width is too small') if inner_w < 100
    shape_on = corner_shape(p) != 'rect'
    ce, cw = corner_checks(p, l)
    errors.concat(ce); warnings.concat(cw)
    errors << l.('Высота слишком мала', 'Height is too small') if h < 2 * t + 60
    errors << l.('Глубина слишком мала', 'Depth is too small') if d < 150
    errors << l.('Подъёмные и складные фасады только для верхних модулей', 'Lift-up and fold fronts are for upper cabinets only') if kind == 'lower' && %w[lift fold].include?(front)
    errors << l.('Ящики только для нижних модулей', 'Drawers are for base cabinets only') if kind == 'upper' && front == 'drawers'
    if mt == 'sink' && front == 'drawers'
      errors << l.('Для модуля под мойку доступны двери или без фасада', 'A sink cabinet can have doors or no front')
    end
    if mt == 'tall' && front == 'drawers'
      errors << l.('Для пенала доступны двери или без фасада', 'A tall cabinet can have doors or no front')
    end
    if mt == 'oven'
      nh = p['niche_h']
      errors << l.("Ниша #{nh.round} мм не помещается в высоту модуля #{h.round} мм", "Niche #{nh.round} mm does not fit into the module height #{h.round} mm") if nh > h - 2 * t - 60
      warnings << l.("Ниша #{nh.round} мм меньше 560 мм: стандартная духовка (595 мм) не встанет", "Niche #{nh.round} mm is under 560 mm: a standard 595 mm oven will not fit") if nh < 560
    end
    if mt == 'tall'
      sp = p['tall_split']
      errors << l.('Высота нижней двери должна быть меньше высоты пенала', 'The lower door height must be less than the cabinet height') if sp > 0 && sp > h - 2 * t - 60
      warnings << l.('Пенал выше 2400 мм: проверь жёсткость и крепление к стене', 'The cabinet is over 2400 mm tall: check rigidity and wall fixing') if h > 2400
    end
    if mt == 'dw'
      warnings << l.("Ширина в свету #{inner_w.round} мм меньше 598 мм: посудомойка 60 см не встанет", "Clear width #{inner_w.round} mm is under 598 mm: a 60 cm dishwasher will not fit") if inner_w < 598 && inner_w > 440
      warnings << l.("Ширина в свету #{inner_w.round} мм: подходит под посудомойку 45 см" , "Clear width #{inner_w.round} mm: fits a 45 cm dishwasher") if inner_w >= 440 && inner_w < 460
    end
    if front == 'doors' && !shape_on && !door_modes_for(p['corner'] != 'none' ? w - p['blind'] : w).include?(p['door_mode'])
      errors << l.('Для такой ширины эта схема дверей не подходит', 'This door layout does not fit this width')
    end
    if front == 'drawers' && errors.empty?
      st = SLIDE_TYPES[p['slide_type']]
      lay = mt == 'oven' ? [{ 'fh' => h - p['niche_h'] - eg - gap / 2.0, 'bh' => oven_box_h(p) }] : drawer_layout(p)
      gs = st['gap']
      bd = box_depth(p)
      errors << l.('Ширина слишком мала для ящиков', 'Width is too small for drawers') if inner_w - 2 * gs < 150
      errors << l.('Запас сзади не может быть отрицательным', 'The rear reserve cannot be negative') if p['drawer_reserve'] < 0
      errors << l.('Добавь хотя бы один ящик', 'Add at least one drawer') if lay.empty?
      if slide_length(p).nil?
        errors << l.("Ящик глубиной #{bd.round} мм короче самой короткой направляющей (#{st['lens'].first} мм): уменьши запас сзади или выбери другой вид направляющих",
                     "A drawer #{bd.round} mm deep is shorter than the shortest slide (#{st['lens'].first} mm): reduce the rear reserve or choose another slide type")
      end
      lay.each_with_index do |lr, i|
        if lr['fh'] < MIN_FH
          errors << l.("Ящик #{i + 1}: фасад #{lr['fh'].round(1)} мм ниже минимума #{MIN_FH} мм", "Drawer #{i + 1}: front #{lr['fh'].round(1)} mm is below the #{MIN_FH} mm minimum")
          break
        end
      end
      if p['drawer_set'] == 'custom' && mt == 'base'
        rest = h - 2 * eg - (lay.size - 1) * gap - lay.sum { |lr| lr['fh'] }
        errors << l.("Сумма высот фасадов не сходится с высотой модуля, остаток #{rest.round(1)} мм", "Front heights do not add up to the module height, remainder #{rest.round(1)} mm") if rest.abs > 0.6
      end
      if errors.empty?
        lay.each_with_index do |lr, i|
          if lr['bh'] > lr['fh'] - 20 + 0.01
            errors << l.("Ящик #{i + 1}: высота коробки #{lr['bh'].round} мм не влезает за фасад #{lr['fh'].round} мм. Увеличь высоту корпуса или выбери ящики пониже",
                         "Drawer #{i + 1}: box height #{lr['bh'].round} mm does not fit behind the #{lr['fh'].round} mm front. Increase the cabinet height or choose lower drawers")
            break
          end
        end
      end
      if errors.empty? && mt == 'oven' && lay[0]['bh'] < 40
        errors << l.('Под духовкой не хватает места для ящика: уменьши высоту ниши или увеличь высоту модуля', 'There is no room for a drawer under the oven: reduce the niche or increase the cabinet height')
      end
      if errors.empty?
        lay.each_with_index do |lr, i|
          if lr['bh'] < st['min_bh']
            warnings << l.("Ящик #{i + 1}: коробка #{lr['bh'].round} мм ниже рекомендуемого минимума #{st['min_bh']} мм для направляющих «#{st['label']}»",
                           "Drawer #{i + 1}: box #{lr['bh'].round} mm is below the recommended minimum of #{st['min_bh']} mm for «#{SLIDE_EN[p['slide_type']][0]}» slides")
            break
          end
        end
        sl = slide_length(p)
        warnings << l.("Длина направляющей #{sl.round} мм при глубине модуля #{d.round} мм: на фасад и заднюю стенку остаётся запас #{(d - sl).round} мм",
                       "Slide length #{sl.round} mm for a #{d.round} mm deep module: #{(d - sl).round} mm is left for the front and back panel") if sl && d - sl > 60
      end
    end
    if mt == 'oven' && front == 'doors' && h - p['niche_h'] - eg - gap / 2.0 < MIN_FH
      errors << l.('Под духовкой слишком мало места для двери', 'There is too little room under the oven for a door')
    end

    # предупреждения
    shelf_mod = !shape_on && ((mt == 'base' && front != 'drawers') || mt == 'tall' || kind == 'upper')
    warnings << l.("Полка шириной #{inner_w.round} мм может провисать: поставь вертикальную стойку или сократи ширину", "A #{inner_w.round} mm wide shelf may sag: add a vertical divider or reduce the width") if nsh > 0 && shelf_mod && inner_w > 800
    if nsh > 0 && shelf_mod
      (0...nsh).each do |i|
        want = (p['shelf_depths'] || [])[i].to_f
        if want > shelf_limit(p) + 0.01
          warnings << l.("Полка #{i + 1}: #{want.round} мм не помещается, укорочена до #{shelf_limit(p).round} мм", "Shelf #{i + 1}: #{want.round} mm does not fit, shortened to #{shelf_limit(p).round} mm")
        end
      end
    end
    if front == 'doors' && !shape_on
      ow_ = p['corner'] != 'none' && mt == 'base' ? w - p['blind'] : w
      dw = p['door_mode'] == '2' ? (ow_ - 2 * eg - gap) / 2.0 : ow_ - 2 * eg
      warnings << l.("Дверь шириной #{dw.round} мм шире 600 мм, лучше разделить на две", "A #{dw.round} mm wide door is wider than 600 mm, better split it in two") if dw > 600
    end
    if %w[lift fold].include?(front)
      n = lift_count(p)
      lw = (w - 2 * eg - (n - 1) * gap) / n.to_f
      warnings << l.("Створка #{lw.round} мм шире #{p['max_leaf'].round} мм: добавь створки", "A #{lw.round} mm leaf is wider than #{p['max_leaf'].round} mm: add leaves") if lw > p['max_leaf'] + 1
    end
    warnings << l.('Верх модуля выше 2500 мм от пола', 'The top of the cabinet is higher than 2500 mm from the floor') if kind == 'upper' && p['hang'] + h > 2500
    warnings << l.('Верхний модуль глубже 400 мм: неудобно и тяжело', 'An upper cabinet deeper than 400 mm is awkward and heavy') if kind == 'upper' && d > 400
    if p['handle'] == 'bar' && %w[doors lift fold].include?(front) && p['handle_cc'] + 132 > h - 2 * eg && mt != 'tall'
      warnings << l.('Ручка слишком длинная для высоты фасада', 'The handle is too long for the front height')
    end

    parts = errors.empty? ? generate(p) : []
    if errors.empty? && parts.empty? && p['tpl_id'].to_s != ''
      errors << l.('Свой шкаф не найден. Нажми «Вернуть обычный»', 'Custom cabinet not found. Press Restore default')
    end
    warnings.concat(corner_clash(p, parts, l)) if errors.empty? && shape_on
    cut = cut_rows(parts, p)
    area = Hash.new(0.0)
    cut.each { |r| area[r['mat']] += r['L'] * r['W'] * r['qty'] / 1_000_000.0 }
    totals = {
      'parts' => cut.sum { |r| r['qty'] },
      'carcass_m2' => area['carcass'], 'facade_m2' => area['facade'], 'hdf_m2' => area['hdf'],
      'carcass_sheets' => (area['carcass'] * WASTE / LDSP_SHEET).ceil,
      'facade_sheets' => (area['facade'] * WASTE / LDSP_SHEET).ceil,
      'hdf_sheets' => (area['hdf'] * WASTE / HDF_SHEET).ceil,
      'edge_m' => cut.sum { |r| r['edge'] * r['qty'] } / 1000.0
    }
    drill = errors.empty? ? drill_result(p, parts) : nil
    spec = spec_rows(p, parts, drill)
    parts.each { |q| q['step'] = asm_step(q) }
    steps = parts.map { |q| q['step'] }.uniq.sort
    asm_steps = steps.each_with_index.map { |s, i| { 'step' => s, 'n' => i + 1, 'label' => L(p, STEP_LABELS[s][0], STEP_LABELS[s][1]) } }
    parts.each { |q| q['sn'] = steps.index(q['step']) + 1 }
    drill_out = drill_pack(p, parts, drill)
    parts.each { |q| q['name'] = trname(p, q['name']); q['grp'] = trgrp(p, q['grp']) }
    cut.each { |r| r['names'] = r['names'].map { |nm| trname(p, nm) } }
    {
      'errors' => errors, 'warnings' => warnings, 'parts' => parts,
      'cut' => cut, 'spec' => spec, 'totals' => totals, 'drill' => drill_out, 'asm_steps' => asm_steps
    }
  end

  MAT_LABEL = { 'carcass' => 'ЛДСП', 'facade' => 'Фасад', 'hdf' => 'ДВП' }
  MAT_LABEL_EN = { 'carcass' => 'Chipboard', 'facade' => 'Front', 'hdf' => 'HDF' }

  def self.cut_rows(parts, p = nil)
    lab = p && p['lang'] == 'en' ? MAT_LABEL_EN : MAT_LABEL
    fe = p ? p['fedge'].to_s : '05'
    rows = {}
    qkeys = []
    parts.select { |q| q['cut'] }.each do |q|
      dims = (q['cd'] || [q['dx'], q['dy'], q['dz']]).sort
      th = dims[0]; wd = dims[1]; ln = dims[2]
      edge = q['edge'].to_f
      et = edge > 0 ? 0.5 : 0
      et = 0 if q['mat'] == 'hdf'
      if q['mat'] == 'facade' && !q['name'].to_s.start_with?('Цоколь') && edge > 0
        # кромка по всем четырём сторонам: 2 мм, поправка размера заготовки; 0,5 мм не вычитаем
        if fe == 'none'
          edge = 0; et = 0
        elsif fe == '2'
          et = 2
          if (edge - 2 * (ln + wd)).abs < 3
            ln -= 4; wd -= 4
            edge = 2 * (ln + wd)
          end
        end
      end
      key = [q['mat'], ln.round(1), wd.round(1), th.round(1), edge.round(0), et]
      r = (rows[key] ||= {
        'names' => [], 'qty' => 0, 'mat' => q['mat'], 'L' => ln, 'W' => wd, 'T' => th, 'edge' => edge, 'et' => et,
        'material' => "#{lab[q['mat']] || q['mat']} #{fmt1(th)}"
      })
      r['qty'] += 1
      r['names'] << q['name'] unless r['names'].include?(q['name'])
      qkeys << [q, key]
    end
    sorted = rows.values.sort_by { |r| [r['mat'], -r['L']] }
    qkeys.each { |q, key| q['ri'] = sorted.index { |r| r.equal?(rows[key]) } }
    sorted
  end

  def self.spec_rows(p, parts, drill = nil)
    l = ->(ru, en) { L(p, ru, en) }
    rows = []
    mt = p['kind'] == 'lower' ? p['mtype'] : 'base'
    dws = (mt != 'dw' || p['dw_sides'])
    iw = dws ? p['w'] - 2 * p['t'] : p['w']
    doors = parts.select { |q| q['name'].start_with?('Дверь') }
    hinges = doors.sum { |q| q['dz'] <= 900 ? 2 : (q['dz'] <= 1600 ? 3 : 4) }
    rows << [l.('Петли с чашкой Ø35', 'Cup hinges Ø35'), hinges, l.('по 2 на дверь до 900 мм высотой, по 3 до 1600 мм, по 4 выше', '2 per door up to 900 mm tall, 3 up to 1600 mm, 4 above')] if hinges > 0
    leaves = parts.select { |q| q['name'].start_with?('Створка крыла') }
    unless leaves.empty?
      fh = leaves[0]['dz']
      fn = fh <= 900 ? 2 : (fh <= 1600 ? 3 : 4)
      rows << [l.('Петли «книжка» (складные)', 'Bi-fold hinges'), fn, l.('соединяют две створки, по 2 до 900 мм, по 3 до 1600 мм', 'join the two leaves: 2 up to 900 mm, 3 up to 1600 mm')]
    end
    drawers = parts.count { |q| q['name'].end_with?('направляющая левая') }
    if drawers > 0
      st = SLIDE_TYPES[p['slide_type']]
      sl = slide_length(p)
      note = l.("длина #{sl ? sl.round : '?'} мм, зазор #{st['gap'].round(1)} мм на сторону", "length #{sl ? sl.round : '?'} mm, #{st['gap'].round(1)} mm clearance per side")
      if st['metal']
        rows << [l.('Ящики металлические (Metabox), комплект', 'Metal drawer boxes (Metabox), set'), drawers, note]
      else
        rows << [l.("Направляющие #{st['short']}, пар", "Slides, #{SLIDE_EN[p['slide_type']][1]}, pairs"), drawers, note]
      end
    end
    lift_parts = parts.select { |q| q['name'].start_with?('Подъёмный фасад') }
    unless lift_parts.empty?
      gas = lift_parts.sum { |q| q['dx'].to_f <= 500.01 ? 1 : 2 }
      rows << [l.('Газовый подъёмник фасада, шт', 'Gas lift for lift-up front, pcs'), gas, l.('фасад до 500 мм шириной один подъёмник, шире 500 мм два', 'one lift for a front up to 500 mm wide, two for wider')]
    end
    folds = parts.count { |q| q['name'].end_with?('нижняя секция') }
    rows << [l.('Складные механизмы, комплект', 'Fold mechanisms, sets'), folds, l.('на фасад, с рычагами и подъёмниками', 'per front, with arms and lifts')] if folds > 0
    rows << [l.('Петли соединения секций, шт', 'Section connecting hinges, pcs'), folds * 2, l.('по 2 на складной фасад', '2 per fold front')] if folds > 0
    handles = parts.count { |q| q['kind'] == 'handle' }
    rows << [l.('Ручки', 'Handles'), handles, l.("межосевое #{p['handle_cc'].round} мм", "centre distance #{p['handle_cc'].round} mm")] if handles > 0
    legs = parts.count { |q| q['kind'] == 'leg' }
    rows << [l.('Ножки регулируемые', 'Adjustable legs'), legs, l.("высота #{p['leg_h'].round} мм", "height #{p['leg_h'].round} mm")] if legs > 0
    pins = parts.count { |q| q['kind'] == 'pin' }
    if pins > 0
      free = p['h'] - 2 * p['t']
      rws = [((free - 100) / p['sys_step']).floor + 1, 1].max
      rows << [l.('Полкодержатели', 'Shelf pins'), pins, l.('по 4 на полку', '4 per shelf')]
      rows << [l.('Отверстия Ø5 под полкодержатели', 'Ø5 holes for shelf pins'), rws * 4, l.("система #{p['sys_step'].round} мм, два ряда в каждой боковине, #{p['sys_edge'].round} мм от кромки", "#{p['sys_step'].round} mm system, two rows in each side, #{p['sys_edge'].round} mm from the edge")]
    end
    case mt
    when 'oven'
      rows << [l.('Ниша под духовку', 'Oven niche'), 1, l.("в свету #{iw.round} × #{p['niche_h'].round} мм", "clear #{iw.round} × #{p['niche_h'].round} mm")]
    when 'dw'
      rows << [l.('Ниша под посудомойку', 'Dishwasher niche'), 1, l.("в свету #{iw.round} мм шириной", "clear width #{iw.round} mm")]
      rows << [l.('Комплект крепления фасада посудомойки', 'Dishwasher front fixing kit'), 1, l.('по инструкции производителя', 'per manufacturer instructions')] if parts.any? { |q| q['name'] == 'Фасад посудомойки' }
    when 'base'
      if corner_shape(p) != 'rect'
        if corner_shape(p) == 'l90'
          rows << [l.('Угол из двух модулей', 'Corner from two units'), 2, l.("модуль A #{p['duo_corner'] == 'A' ? (p['w']).round : (p['w'] - p['d'] - p['spacer']).round} мм вдоль задней стены, модуль B вдоль боковой, фальш-планка #{p['spacer'].round} мм", "unit A along the back wall, unit B along the side wall, false strip #{p['spacer'].round} mm")]
        else
          rows << [l.('Угловой модуль 45° (диагональный)', 'Corner cabinet 45° (diagonal)'), 1,
                   l.("крылья #{p['w'].round} × #{p['w2'].round} мм, глубина #{p['d'].round} мм", "wings #{p['w'].round} × #{p['w2'].round} mm, depth #{p['d'].round} mm")]
        end
      end
      rows << [l.('Угловой модуль (глухая зона)', 'Corner cabinet (blind zone)'), 1, l.("глухая зона #{p['blind'].round} мм, #{p['corner'] == 'left' ? 'слева' : 'справа'}", "blind zone #{p['blind'].round} mm, on the #{p['corner'] == 'left' ? 'left' : 'right'}")] if p['corner'] != 'none'
    when 'sink'
      rows << [l.('Модуль под мойку', 'Sink cabinet'), 1, l.('проём под сифон и трубы вырезать по месту', 'cut the opening for the trap and pipes on site')]
    end
    rows.concat(asm_rows(p, parts, drill, mt))
    rows << [l.('Навес регулируемый, шт', 'Adjustable hanger, pcs'), 2, l.('по 2 на верхний модуль', '2 per upper cabinet')] if p['kind'] == 'upper'
    rows << [l.('Сушка для посуды, шт', 'Dish rack, pcs'), 1, l.("ширина модуля #{p['w'].round} мм", "cabinet width #{p['w'].round} mm")] if p['kind'] == 'upper' && p['dryer']
    rows << [l.('Поддон алюминиевый под мойку, шт', 'Aluminium sink tray, pcs'), 1, l.("ширина модуля #{p['w'].round} мм", "cabinet width #{p['w'].round} mm")] if mt == 'sink' && p['tray']
    rows
  end
end

require_relative 'corner'
require_relative 'drill'
require_relative 'drill_out'
