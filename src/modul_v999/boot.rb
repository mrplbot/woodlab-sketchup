# encoding: UTF-8
# Загрузчик WOODLAB. Кнопки и меню создаются здесь, ДО загрузки основного кода, поэтому они появляются всегда.
# Если main.rb не загрузился, ошибка показывается окном и пишется в %APPDATA%/WOODLAB/load.log.
require 'fileutils'
require 'tmpdir'

module ModulV999
  BOOT_DIR = File.dirname(__FILE__)
  TITLE = 'WOODLAB v9.9.9'

  def self.boot_log(msg)
    base = ENV['APPDATA'] || ENV['HOME'] || Dir.tmpdir
    d = File.join(base, 'WOODLAB')
    FileUtils.mkdir_p(d)
    File.open(File.join(d, 'load.log'), 'a:UTF-8') { |f| f.puts("#{Time.now.strftime('%Y-%m-%d %H:%M:%S')} #{TITLE}: #{msg}") }
  rescue Exception
    nil
  end

  def self.load_main
    return true if @main_ok
    require File.join(BOOT_DIR, 'main.rb')
    @main_ok = true
    boot_log('main.rb загружен')
    true
  rescue Exception => e
    @main_err = "#{e.class}: #{e.message}\n" + (e.backtrace || []).first(6).join("\n")
    boot_log("ОШИБКА загрузки main.rb: #{@main_err}")
    false
  end

  def self.boot_error(text)
    UI.messagebox("WOODLAB: ошибка\n#{text}\n\nПодробности: #{File.join(ENV['APPDATA'] || '', 'WOODLAB', 'load.log')}")
  rescue Exception
    nil
  end

  # открыть окно и выполнить в нём команду: сразу, если окно уже открыто, иначе когда оно загрузится
  def self.open_with(js)
    was_open = @dlg && @dlg.visible?
    @pending_js = js unless was_open
    show_dialog('lower')
    @dlg.execute_script(js) if was_open
  end

  # действие кнопки: при необходимости догружает main.rb и показывает ошибку, а не молчит
  def self.act(name)
    unless load_main
      boot_error(@main_err.to_s)
      return
    end
    case name
    when :lower
      show_dialog('lower')
    when :edit
      edit_selected
    when :wt
      open_with("openWt(#{wt_defaults.to_json})")
    when :dtl
      open_with('openDtl()')
    end
  rescue Exception => e
    boot_log("ОШИБКА действия #{name}: #{e.class}: #{e.message} #{(e.backtrace || []).first(4).join(' | ')}")
    boot_error("#{e.class}: #{e.message}")
  end

  unless file_loaded?(__FILE__)
    boot_log('старт')
    begin
      icon_dir = File.join(BOOT_DIR, 'icons')
      ru = Sketchup.get_locale.to_s =~ /\Aru/i
      mk = lambda do |ru_name, en_name, icon, ru_tip, en_tip, ru_sb, en_sb, act|
        c = UI::Command.new(ru ? ru_name : en_name) { ModulV999.act(act) }
        c.small_icon = File.join(icon_dir, "#{icon}_24.png")
        c.large_icon = File.join(icon_dir, "#{icon}_32.png")
        c.tooltip = ru ? ru_tip : en_tip
        c.status_bar_text = ru ? ru_sb : en_sb
        c
      end
      cmd_lower = mk.call('Конструктор кухонных модулей', 'Kitchen cabinet builder', 'lower', 'Конструктор кухонных модулей', 'Kitchen cabinet builder',
                          'Конструктор кухонных модулей: нижние, верхние, мои модули', 'Kitchen cabinet builder: base, upper, my cabinets', :lower)
      cmd_edit = mk.call('Редактировать выбранный модуль', 'Edit selected cabinet', 'edit', 'Редактировать выбранный модуль', 'Edit selected cabinet',
                         'Открыть выбранный модуль в конструкторе', 'Open the selected cabinet in the builder', :edit)
      cmd_wt = mk.call('Столешница', 'Worktop', 'wt', 'Столешница по нижним модулям', 'Worktop over base cabinets',
                       'Построить столешницу по нижним модулям', 'Build a worktop over the base cabinets', :wt)
      cmd_dtl = mk.call('Деталировка', 'Detailing', 'dtl', 'Деталировка: раскрой, кромка, столешница, план сборки, фурнитура', 'Detailing: cutting, edging, worktop, assembly plan, hardware',
                        'Деталировка по выделенным модулям или по всей модели', 'Detailing for the selected cabinets or the whole model', :dtl)
      sub = UI.menu('Extensions').add_submenu(TITLE)
      [cmd_lower, cmd_edit, cmd_wt, cmd_dtl].each { |c| sub.add_item(c) }
      tb = UI::Toolbar.new(TITLE)
      [cmd_lower, cmd_edit, cmd_dtl].each { |c| tb.add_item(c) }
      tb.restore
      tb.show
      UI.start_timer(1.5, false) { begin; tb.show; rescue Exception; nil; end }
      boot_log('кнопки и меню созданы')
    rescue Exception => e
      boot_log("ОШИБКА создания кнопок: #{e.class}: #{e.message} #{(e.backtrace || []).first(4).join(' | ')}")
      boot_error("#{e.class}: #{e.message}")
    end
    boot_error(@main_err.to_s) unless load_main
    file_loaded(__FILE__)
  end
end
