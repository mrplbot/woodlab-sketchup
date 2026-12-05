# encoding: UTF-8
module ModulV999
  def self.fmt1(x)
    x = x.to_f
    (x - x.round).abs < 0.05 ? x.round.to_s : format('%.1f', x)
  end

  def self.drill_pack(p, parts, drill)
    ru = p['lang'] != 'en'
    if drill.nil?
      return { 'na' => true, 'note' => L(p, 'Исправь ошибки в параметрах: схема сверловки строится после расчёта.', 'Fix the parameter errors first: the drilling layout is built after the calculation.') }
    end
    lab = ru ? HOLE_RU : HOLE_EN
    edl = ru ? EDGE_RU : EDGE_EN
    sheets = drill['sheets'].map do |s|
      nm = s['name']
      if s['nums'] && s['nums'].size > 1
        a = s['nums'].min; b = s['nums'].max
        rng = (b - a + 1 == s['nums'].size) ? "#{a}–#{b}" : s['nums'].sort.join(', ')
        nm = ru ? nm.sub(/\AЯщик \d+/, "Ящик #{rng}") : trname(p, nm).sub(/\ADrawer \d+/, "Drawer #{rng}")
      else
        nm = trname(p, nm)
      end
      {
        'name' => nm, 'poly' => s['poly'], 'L' => s['L'], 'W' => s['W'], 'T' => s['T'], 'qty' => s['qty'],
        'holes' => s['holes'].map { |h| h.merge('label' => lab[h['type']], 'edge_label' => (h['edge'] ? edl[h['edge']] : nil)) }
      }
    end
    grp = {}
    drill['sheets'].each do |s|
      s['holes'].each do |h|
        k = [h['type'], h['d'], h['depth']]
        grp[k] = (grp[k] || 0) + s['qty']
      end
    end
    order = %w[conf conf_pre mf_bolt mf_bore mf_cam dowel_f dowel_e sys]
    table = grp.keys.sort_by { |k| [order.index(k[0]) || 99, k[1], k[2]] }.map do |k|
      { 'type' => k[0], 'label' => lab[k[0]], 'd' => k[1], 'depth' => k[2], 'qty' => grp[k] }
    end
    {
      'na' => false, 'sheets' => sheets, 'table' => table, 'counts' => drill['counts'], 'joints' => drill['joints'], 'types' => drill['types'].map { |t| t.merge('label' => (p['lang'] == 'en' ? (TYPE_EN[t['key']] || trname(p, t['key'])) : t['key']).to_s) },
      'mode' => p['asm'], 'asm_edge' => p['asm_edge'], 'cam_edge' => p['cam_edge'], 'sys_edge' => p['sys_edge'], 'sys_step' => p['sys_step']
    }
  end

  TYPE_EN = { 'Боковина' => 'Side', 'Дно' => 'Bottom', 'Крышка' => 'Top', 'Полка' => 'Shelf', 'Царга' => 'Rail', 'Перегородка' => 'Divider', 'Стенка' => 'Wall panel', 'Стойка' => 'Post', 'Ящик:' => 'Drawer:', 'Планка' => 'Strip', 'Фальш' => 'False panel' }

  def self.asm_rows(p, parts, drill, mt)
    l = ->(ru, en) { L(p, ru, en) }
    rows = []
    if drill.nil?
      n_screw = case mt when 'dw' then 6 when 'tall' then 20 else (p['kind'] == 'lower' ? 14 : 12) end
      rows << [l.('Конфирмат', 'Confirmat'), n_screw, l.('соединение боковин с дном и крышкой или царгами', 'joining sides to bottom, top or rails')]
      return rows
    end
    c = drill['counts']
    conf = c['conf']
    if conf > 0
      rows << [l.('Конфирмат', 'Confirmat'), conf, l.("#{fmt1(p['conf_d'])}×50, сверло Ø#{fmt1(p['conf_d'])} в пласти, Ø#{fmt1(p['conf_pre'])} в торце", "#{fmt1(p['conf_d'])}×50, drill Ø#{fmt1(p['conf_d'])} in the face, Ø#{fmt1(p['conf_pre'])} in the edge")]
      rows << [l.('Заглушки на конфирматы', 'Confirmat caps'), conf, l.('по цвету корпуса', 'matching the carcass colour')]
    end
    mf = c['mf_cam']
    if mf > 0
      rows << [l.("Эксцентрики Ø#{fmt1(p['cam_d'])} (минификс)", "Eccentric cams Ø#{fmt1(p['cam_d'])} (Minifix)"), mf, l.("ось #{fmt1(p['cam_edge'])} мм от торца", "axis #{fmt1(p['cam_edge'])} mm from the end")]
      rows << [l.('Стяжки-болты минификс', 'Minifix connecting bolts'), mf, l.('по одной на эксцентрик', 'one per cam')]
    end
    dw = c['dowel_e']
    rows << [l.("Шканты Ø#{fmt1(p['dowel_d'])}×30", "Dowels Ø#{fmt1(p['dowel_d'])}×30"), dw, l.('между точками крепления, на клей', 'between the fastening points, glued')] if dw > 0
    if p['asm_back'] && p['back'] == 'overlay' && mt != 'dw'
      per = 2 * (p['w'] + p['h'])
      rows << [l.('Саморезы 3,5×16 под заднюю стенку', 'Screws 3.5×16 for the back panel'), (per / 200.0).ceil, l.('шаг 200 мм по периметру, в торцы деталей корпуса', '200 mm pitch around the perimeter into the carcass edges')]
    end
    rows
  end
end
