# encoding: UTF-8
# Расчёт столешницы по рядам нижних модулей. Чистая геометрия в мм, без обращения к SketchUp,
# чтобы можно было проверять отдельно.
module ModulV999
  module Worktop
    STOCKS = [3000, 4000].freeze
    MIN_PIECE = 300.0

    # mods: [{ 'x0','x1','y0','y1' (габарит корпуса в мире), 'fx','fy' (куда смотрит фасад, единичный по оси),
    #          'd' глубина корпуса, 'ztop' верх корпуса }]
    # opts: front (свес спереди от плоскости фасада корпуса), rear (зазор до стены), ends, thick, stock (0 = авто)
    def self.plan(mods, opts)
      front = opts['front'].to_f
      rear = opts['rear'].to_f
      ends = opts['ends'].to_f
      rects = mods.map { |m| [m, extend_rect(m, front, rear)] }
      runs = cluster(rects)
      runs.each { |r| r['x0'] -= ends if r['long'] == :x; r['x1'] += ends if r['long'] == :x }
      runs.each do |r|
        next unless r['long'] == :y
        r['y0'] -= ends
        r['y1'] += ends
      end
      trimmed = trim(runs)
      pieces = []
      notes = []
      trimmed.each_with_index do |r, ri|
        len = r['long'] == :x ? r['x1'] - r['x0'] : r['y1'] - r['y0']
        dep = r['long'] == :x ? r['y1'] - r['y0'] : r['x1'] - r['x0']
        stock = opts['stock'].to_f
        parts = [len]
        notes << { 'run' => ri + 1, 'length' => len, 'depth' => dep, 'stock' => stock, 'pieces' => 1, 'trimmed' => r['trimmed'], 'over' => (stock > 0 && len > stock + 0.5) || len > 4000.5 }
        pos = 0.0
        parts.each_with_index do |pl, pi|
          a0 = (r['long'] == :x ? r['x0'] : r['y0']) + pos
          a1 = a0 + pl
          rect = if r['long'] == :x
                   { 'x0' => a0, 'x1' => a1, 'y0' => r['y0'], 'y1' => r['y1'] }
                 else
                   { 'x0' => r['x0'], 'x1' => r['x1'], 'y0' => a0, 'y1' => a1 }
                 end
          pieces << rect.merge('run' => ri + 1, 'no' => pi + 1, 'L' => pl, 'W' => dep, 'T' => opts['thick'].to_f,
                               'z' => r['ztop'], 'stock' => stock)
          pos += pl
        end
      end
      { 'pieces' => pieces, 'runs' => notes }
    end

    def self.extend_rect(m, front, rear)
      x0, x1, y0, y1 = m['x0'], m['x1'], m['y0'], m['y1']
      fx, fy = m['fx'], m['fy']
      if fy == -1 then y0 -= front; y1 += rear
      elsif fy == 1 then y1 += front; y0 -= rear
      elsif fx == -1 then x0 -= front; x1 += rear
      else x1 += front; x0 -= rear
      end
      { 'x0' => x0, 'x1' => x1, 'y0' => y0, 'y1' => y1 }
    end

    # объединяем соседние модули одной стороны в ряд
    def self.cluster(rects)
      runs = []
      rects.group_by { |m, _r| [m['fx'], m['fy']] }.each do |(fx, fy), list|
        long = fy.zero? ? :y : :x
        # у модулей одного ряда передняя линия должна совпадать (с точностью 10 мм)
        list.group_by { |m, _r| (line_of(m, fx, fy) / 10.0).round }.each_value do |same|
          sorted = same.sort_by { |_m, r| long == :x ? r['x0'] : r['y0'] }
          cur = nil
          flush = lambda do
            next unless cur
            rs = cur[:rs]
            runs << { 'long' => long, 'ztop' => cur[:ztop], 'trimmed' => false,
                      'x0' => rs.map { |r| r['x0'] }.min, 'x1' => rs.map { |r| r['x1'] }.max,
                      'y0' => rs.map { |r| r['y0'] }.min, 'y1' => rs.map { |r| r['y1'] }.max }
          end
          sorted.each do |m, r|
            lo = long == :x ? r['x0'] : r['y0']
            hi = long == :x ? r['x1'] : r['y1']
            if cur && lo <= cur[:hi] + 30
              cur[:hi] = [cur[:hi], hi].max
              cur[:rs] << r
              cur[:ztop] = [cur[:ztop], m['ztop']].max
            else
              flush.call
              cur = { hi: hi, rs: [r], ztop: m['ztop'] }
            end
          end
          flush.call
        end
      end
      runs
    end

    def self.line_of(m, fx, fy)
      if fy == -1 then m['y0']
      elsif fy == 1 then m['y1']
      elsif fx == -1 then m['x0']
      else m['x1']
      end
    end

    # на углу ряды пересекаются: более длинный ряд остаётся целым, второй стыкуется встык
    def self.trim(runs)
      order = runs.sort_by { |r| -(r['long'] == :x ? r['x1'] - r['x0'] : r['y1'] - r['y0']) }
      kept = []
      order.each do |r|
        kept.each do |a|
          next unless r['x0'] < a['x1'] && r['x1'] > a['x0'] && r['y0'] < a['y1'] && r['y1'] > a['y0']
          lo, hi = r['long'] == :x ? %w[x0 x1] : %w[y0 y1]
          if a[lo] <= r[lo] && a[hi] < r[hi]
            r[lo] = a[hi]
          elsif a[hi] >= r[hi] && a[lo] > r[lo]
            r[hi] = a[lo]
          end
          r['trimmed'] = true
        end
        kept << r if (r['long'] == :x ? r['x1'] - r['x0'] : r['y1'] - r['y0']) > 1
      end
      kept
    end

    # раскладка длины ряда по заготовкам: stock 0 = подобрать 3000 или 4000
    def self.split(len, stock)
      options = stock > 0 ? [stock] : STOCKS.map(&:to_f)
      best = nil
      options.each do |s|
        parts = pieces_for(len, s)
        waste = s * parts.size - len
        key = [parts.size, waste]
        best = [key, s, parts] if best.nil? || (key <=> best[0]) < 0
      end
      [best[1], best[2]]
    end

    def self.pieces_for(len, s)
      n = (len / s).floor
      rest = len - n * s
      parts = Array.new(n, s)
      if rest > 0.5
        if n > 0 && rest < MIN_PIECE
          parts[-1] = s - (MIN_PIECE - rest)
          parts << MIN_PIECE
        else
          parts << rest
        end
      end
      parts
    end
  end
end
