# heatmap_view.rb
#
# Copyright 2025 Flavio de Vasconcellos Correa
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.
#
# SPDX-License-Identifier: GPL-3.0-or-later

module Merkato
  module Views
    # Rectangle representing a single stock tile.
    class Rectangle
      attr_accessor :x, :y, :width, :height, :stock

      def initialize(x, y, width, height, stock = nil)
        @x = x.to_f
        @y = y.to_f
        @width = width.to_f
        @height = height.to_f
        @stock = stock
      end
    end

    # Yahoo-style heatmap using a simple grid layout.
    class HeatmapView < Gtk::DrawingArea
      type_register

      def initialize
        super

        self.hexpand = true
        self.vexpand = true

        @stocks = []
        @rectangles = []
        @hovered_rect = nil
        @last_width = 0
        @last_height = 0

        @on_stock_selected = []

        setup_drawing
        setup_events
      end

      def stocks=(stocks)
        @stocks = stocks || []
        @last_width = 0
        @last_height = 0
        calculate_layout
        queue_draw
      end

      def on_stock_selected(&block)
        @on_stock_selected << block
      end

      private

      def setup_drawing
        set_draw_func do |_area, cr, width, height|
          on_draw(cr, width, height)
        end
      end

      def setup_events
        # Motion controller
        motion = Gtk::EventControllerMotion.new
        motion.signal_connect('motion') { |_ctrl, x, y| on_motion(x, y) }
        motion.signal_connect('leave') { on_leave }
        add_controller(motion)

        # Click controller
        click = Gtk::GestureClick.new
        click.signal_connect('pressed') { |_gesture, _n, x, y| on_click(x, y) }
        add_controller(click)

        # Tooltip
        self.has_tooltip = true
        signal_connect('query-tooltip') { |_widget, x, y, _keyboard, tooltip| on_query_tooltip(x, y, tooltip) }
      end

      def calculate_layout(width = nil, height = nil)
        width ||= self.width
        height ||= self.height

        return @rectangles = [] if width <= 0 || height <= 0

        # Use cache if dimensions haven't changed
        return if width == @last_width && height == @last_height && !@rectangles.empty?

        @last_width = width
        @last_height = height
        @rectangles = []

        return if @stocks.empty?

        # Calculate grid dimensions
        n = @stocks.size
        cols = Math.sqrt(n * width / height).ceil
        rows = (n.to_f / cols).ceil

        gap = 2
        cell_width = (width - (cols + 1) * gap) / cols
        cell_height = (height - (rows + 1) * gap) / rows

        @stocks.each_with_index do |stock, i|
          col = i % cols
          row = i / cols

          x = gap + col * (cell_width + gap)
          y = gap + row * (cell_height + gap)

          @rectangles << Rectangle.new(x, y, cell_width, cell_height, stock)
        end
      end

      def get_color_for_stock(stock, is_hover = false)
        cp = (stock.change_pct || 0.0).to_f.abs
        max_ref = 0.08
        t = [cp / max_ref, 1.0].min

        if stock.change_pct >= 0
          # Green
          base = [0.15, 0.60, 0.20]
          high = [0.05, 0.95, 0.25]
        else
          # Red
          base = [0.70, 0.15, 0.15]
          high = [0.95, 0.05, 0.05]
        end

        r = base[0] + (high[0] - base[0]) * t
        g = base[1] + (high[1] - base[1]) * t
        b = base[2] + (high[2] - base[2]) * t

        if is_hover
          r = [1.0, r + 0.15].min
          g = [1.0, g + 0.15].min
          b = [1.0, b + 0.15].min
        end

        [r, g, b]
      end

      def on_draw(cr, width, height)
        calculate_layout(width, height)

        # Background
        cr.set_source_rgb(0.08, 0.08, 0.10)
        cr.paint

        if @rectangles.empty?
          cr.set_source_rgb(0.7, 0.7, 0.7)
          cr.select_font_face('Sans', Cairo::FONT_SLANT_NORMAL, Cairo::FONT_WEIGHT_NORMAL)
          cr.set_font_size(16)
          text = 'No stocks in this category'
          ext = cr.text_extents(text)
          x = (width - ext.width) / 2
          y = (height + ext.height) / 2
          cr.move_to(x, y)
          cr.show_text(text)
          return
        end

        # Draw stock tiles
        @rectangles.each do |rect|
          next unless rect.stock

          is_hover = rect == @hovered_rect
          r, g, b = get_color_for_stock(rect.stock, is_hover)
          cr.set_source_rgb(r, g, b)
          cr.rectangle(rect.x, rect.y, rect.width, rect.height)
          cr.fill
        end

        # Draw borders
        cr.set_line_width(1.0)
        cr.set_source_rgb(0.12, 0.12, 0.14)
        @rectangles.each do |rect|
          cr.rectangle(rect.x, rect.y, rect.width, rect.height)
          cr.stroke
        end

        # Draw text
        @rectangles.each do |rect|
          draw_stock_text(cr, rect)
        end
      end

      def draw_stock_text(cr, rect)
        stock = rect.stock
        return unless stock
        return if rect.width < 48 || rect.height < 26

        symbol = stock.symbol || '?'
        cp_percent = (stock.change_pct || 0.0) * 100.0
        change_text = format('%+.1f%%', cp_percent)

        cr.set_source_rgb(1.0, 1.0, 1.0)

        # Symbol
        cr.select_font_face('Sans', Cairo::FONT_SLANT_NORMAL, Cairo::FONT_WEIGHT_BOLD)
        sym_size = [18.0, rect.height * 0.45, [10.0, rect.width * 0.28].max].min
        cr.set_font_size(sym_size)

        ext_sym = cr.text_extents(symbol)
        sym_x = rect.x + (rect.width - ext_sym.width) / 2
        sym_y = rect.y + rect.height * 0.45
        cr.move_to(sym_x, sym_y)
        cr.show_text(symbol)

        # Change %
        cr.select_font_face('Sans', Cairo::FONT_SLANT_NORMAL, Cairo::FONT_WEIGHT_NORMAL)
        ch_size = [14.0, rect.height * 0.30, [9.0, rect.width * 0.24].max].min
        cr.set_font_size(ch_size)

        ext_ch = cr.text_extents(change_text)
        ch_x = rect.x + (rect.width - ext_ch.width) / 2
        ch_y = sym_y + ext_ch.height + 2
        cr.move_to(ch_x, ch_y)
        cr.show_text(change_text)

        # Price (if enough room)
        return unless rect.width > 90 && rect.height > 55

        price = stock.price
        return unless price

        price_text = format('$%.2f', price)
        cr.select_font_face('Sans', Cairo::FONT_SLANT_NORMAL, Cairo::FONT_WEIGHT_NORMAL)
        cr.set_font_size(14.0)
        ext_p = cr.text_extents(price_text)
        px = rect.x + (rect.width - ext_p.width) / 2
        py = rect.y + rect.height - 6
        cr.move_to(px, py)
        cr.show_text(price_text)
      end

      def find_rect_at(x, y)
        @rectangles.find do |rect|
          x >= rect.x && x <= rect.x + rect.width &&
            y >= rect.y && y <= rect.y + rect.height
        end
      end

      def on_motion(x, y)
        rect = find_rect_at(x, y)
        if rect != @hovered_rect
          @hovered_rect = rect
          queue_draw

          if rect
            self.cursor = Gdk::Cursor.new('pointer')
          else
            self.cursor = nil
          end
        end
      end

      def on_leave
        if @hovered_rect
          @hovered_rect = nil
          queue_draw
        end
        self.cursor = nil
      end

      def on_click(x, y)
        rect = find_rect_at(x, y)
        return unless rect&.stock

        @on_stock_selected.each { |cb| cb.call(rect.stock) }
      end

      def on_query_tooltip(x, y, tooltip)
        rect = find_rect_at(x, y)
        return false unless rect&.stock

        stock = rect.stock
        cp_percent = (stock.change_pct || 0.0) * 100.0

        text = "<b>#{stock.symbol}</b>"
        text += " - #{stock.long_name}" if stock.long_name && !stock.long_name.empty?
        text += "\n\n"
        text += "<b>Price:</b> $#{format('%.2f', stock.price)}\n" if stock.price
        text += "<b>Change:</b> #{format('%+.2f', cp_percent)}%\n"
        text += "<b>Change $:</b> $#{format('%+.2f', stock.change)}\n" if stock.change
        text += "<b>Sector:</b> #{stock.sector}\n" if stock.sector && !stock.sector.empty?
        text += "<b>Industry:</b> #{stock.industry}" if stock.industry && !stock.industry.empty?

        tooltip.set_markup(text)
        true
      end
    end
  end
end
