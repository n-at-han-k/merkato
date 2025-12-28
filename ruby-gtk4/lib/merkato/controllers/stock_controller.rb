# stock_controller.rb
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
  module Controllers
    # Controller that manages business logic related to stocks.
    # Responsible for: search, update, persistence and auto-update.
    class StockController
      attr_reader :update_interval, :watchlist_manager, :yahoo_request, :alert_manager
      attr_accessor :is_paused

      def initialize(update_interval: 60)
        @update_interval = update_interval
        @timeout_id = nil
        @is_paused = false
        @is_searching = false
        @is_refreshing = false

        @symbols = []
        @symbols_mutex = Mutex.new

        @watchlist_manager = Managers::WatchlistManager.new
        @yahoo_request = Managers::YahooRequest.new
        @alert_manager = Managers::AlertManager.new

        # Event callbacks
        @on_search_started = []
        @on_search_completed = []
        @on_search_error = []
        @on_refresh_started = []
        @on_refresh_completed = []
        @on_refresh_error = []
        @on_stock_added = []
        @on_stock_removed = []
        @on_watchlist_loaded = []
        @on_alerts_triggered = []
      end

      # === Properties ===

      def symbols
        @symbols_mutex.synchronize { @symbols.dup }
      end

      def has_symbol?(symbol)
        @symbols_mutex.synchronize { @symbols.include?(symbol) }
      end

      # === Search ===

      def search_stocks(symbols_input)
        return if @is_searching

        symbols_input = symbols_input.strip.upcase
        new_symbols = symbols_input.split(',').map(&:strip).reject(&:empty?)

        @symbols_mutex.synchronize do
          new_symbols.reject! { |s| @symbols.include?(s) }
        end

        return if new_symbols.empty?

        puts "DEBUG: Starting search for #{new_symbols.size} symbols: #{new_symbols}"
        @is_searching = true
        notify_search_started

        Thread.new do
          do_search(new_symbols)
        end
      end

      # === Refresh ===

      def refresh_stocks
        return true if @is_refreshing

        @is_refreshing = true
        notify_refresh_started

        symbols_copy = symbols

        Thread.new do
          do_refresh(symbols_copy)
        end

        true
      end

      # === Watchlist Management ===

      def remove_stock(symbol)
        @symbols_mutex.synchronize do
          if @symbols.include?(symbol)
            @symbols.delete(symbol)
            notify_stock_removed(symbol)
            return true
          end
        end
        false
      end

      def load_watchlist
        stocks_data = @watchlist_manager.load

        if stocks_data.any?
          @symbols_mutex.synchronize do
            @symbols = stocks_data.map { |s| s['symbol'] || s[:symbol] }
          end
        end

        sort_order = @watchlist_manager.load_sort_order
        notify_watchlist_loaded(stocks_data)

        [stocks_data, sort_order]
      end

      def save_watchlist(stocks = nil)
        return true if stocks.nil?

        puts "DEBUG: Saving watchlist with #{stocks.size} stocks"
        @watchlist_manager.save(stocks)
      end

      def save_sort_order(sort_order)
        @watchlist_manager.save_sort_order(sort_order)
      end

      # === Auto-update ===

      def start_auto_update
        return if @timeout_id

        @is_paused = false
        @timeout_id = GLib.timeout_add_seconds(@update_interval) do
          refresh_stocks unless @is_paused
          true # Continue the timeout
        end
      end

      def pause_auto_update
        if @timeout_id
          GLib.source_remove(@timeout_id)
          @timeout_id = nil
          @is_paused = true
        end
      end

      def restart_auto_update
        pause_auto_update
        start_auto_update
      end

      def stop_auto_update
        pause_auto_update
        @is_paused = false
      end

      # === Configuration ===

      def update_interval=(interval)
        @update_interval = [10, interval].max
        restart_auto_update if @timeout_id
      end

      def configure_yahoo_request(batch_size: nil, max_workers: nil)
        @yahoo_request.batch_size = batch_size if batch_size
        @yahoo_request.max_workers = max_workers if max_workers
      end

      # === Event Subscriptions ===

      def on_search_started(&block); @on_search_started << block; end
      def on_search_completed(&block); @on_search_completed << block; end
      def on_search_error(&block); @on_search_error << block; end
      def on_refresh_started(&block); @on_refresh_started << block; end
      def on_refresh_completed(&block); @on_refresh_completed << block; end
      def on_refresh_error(&block); @on_refresh_error << block; end
      def on_stock_added(&block); @on_stock_added << block; end
      def on_stock_removed(&block); @on_stock_removed << block; end
      def on_watchlist_loaded(&block); @on_watchlist_loaded << block; end
      def on_alerts_triggered(&block); @on_alerts_triggered << block; end

      private

      def do_search(new_symbols)
        begin
          puts "DEBUG: Executing fetch for #{new_symbols}"
          results, errors = @yahoo_request.fetch(new_symbols)
          puts "DEBUG: Fetch completed - #{results.size} successes, #{errors.size} errors"

          GLib.idle_add do
            on_search_completed_callback(results, errors)
            false
          end
        rescue StandardError => e
          warn "ERROR: Search error: #{e.message}"
          GLib.idle_add do
            on_search_error_callback(e.message)
            false
          end
        ensure
          GLib.idle_add do
            @is_searching = false
            false
          end
        end
      end

      def do_refresh(symbols_to_refresh)
        begin
          results, errors = @yahoo_request.fetch(symbols_to_refresh)

          GLib.idle_add do
            on_refresh_completed_callback(results, errors)
            false
          end
        rescue StandardError => e
          warn "Refresh error: #{e.message}"
          GLib.idle_add do
            on_refresh_error_callback(e.message)
            false
          end
        ensure
          GLib.idle_add do
            @is_refreshing = false
            false
          end
        end
      end

      def on_search_completed_callback(results, errors)
        puts "DEBUG: on_search_completed called with #{results.size} results"

        results.each do |symbol, stock|
          puts "DEBUG: Processing stock #{symbol}: #{stock.long_name}"
          @symbols_mutex.synchronize do
            unless @symbols.include?(stock.symbol)
              @symbols << stock.symbol
              puts "DEBUG: Symbol #{stock.symbol} added to internal list"
            end
          end

          puts "DEBUG: Emitting 'stock-added' for #{stock.symbol}"
          notify_stock_added(stock)
        end

        notify_search_completed(results, errors)
      end

      def on_search_error_callback(error_msg)
        notify_search_error(error_msg)
      end

      def on_refresh_completed_callback(results, errors)
        notify_refresh_completed(results, errors)
        check_alerts(results)
      end

      def on_refresh_error_callback(error_msg)
        notify_refresh_error(error_msg)
      end

      def check_alerts(results)
        return if results.empty?

        prices = results.transform_values(&:price)
        triggered = @alert_manager.check_all_alerts(prices)

        if triggered.any?
          puts "DEBUG: #{triggered.size} alerts triggered"
          notify_alerts_triggered(triggered)
        end
      end

      # Event notifications
      def notify_search_started; @on_search_started.each(&:call); end
      def notify_search_completed(results, errors); @on_search_completed.each { |cb| cb.call(results, errors) }; end
      def notify_search_error(msg); @on_search_error.each { |cb| cb.call(msg) }; end
      def notify_refresh_started; @on_refresh_started.each(&:call); end
      def notify_refresh_completed(results, errors); @on_refresh_completed.each { |cb| cb.call(results, errors) }; end
      def notify_refresh_error(msg); @on_refresh_error.each { |cb| cb.call(msg) }; end
      def notify_stock_added(stock); @on_stock_added.each { |cb| cb.call(stock) }; end
      def notify_stock_removed(symbol); @on_stock_removed.each { |cb| cb.call(symbol) }; end
      def notify_watchlist_loaded(data); @on_watchlist_loaded.each { |cb| cb.call(data) }; end
      def notify_alerts_triggered(alerts); @on_alerts_triggered.each { |cb| cb.call(alerts) }; end
    end
  end
end
