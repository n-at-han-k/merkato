# category_model.rb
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
  module Models
    # Model to manage stock categorization by sector/type.
    class CategoryModel
      CATEGORIES = {
        'All' => {
          filter: nil,
          label: 'All Stocks',
          icon: 'view-list-symbolic'
        },
        'Cryptocurrency' => {
          filter: { quote_type: 'CRYPTOCURRENCY' },
          label: 'Cryptocurrency',
          icon: 'emblem-money-symbolic'
        },
        'Technology' => {
          filter: { sector: 'Technology' },
          label: 'Technology',
          icon: 'computer-symbolic'
        },
        'Healthcare' => {
          filter: { sector: 'Healthcare' },
          label: 'Healthcare',
          icon: 'hospital-symbolic'
        },
        'Energy' => {
          filter: { sector: 'Energy' },
          label: 'Energy',
          icon: 'battery-full-symbolic'
        },
        'Financial' => {
          filter: { sector: 'Financial Services' },
          label: 'Financial Services',
          icon: 'bank-symbolic'
        },
        'Consumer Cyclical' => {
          filter: { sector: 'Consumer Cyclical' },
          label: 'Consumer Cyclical',
          icon: 'shopping-cart-symbolic'
        },
        'Consumer Defensive' => {
          filter: { sector: 'Consumer Defensive' },
          label: 'Consumer Defensive',
          icon: 'basket-symbolic'
        },
        'Industrial' => {
          filter: { sector: 'Industrials' },
          label: 'Industrial',
          icon: 'factory-symbolic'
        },
        'Real Estate' => {
          filter: { sector: 'Real Estate' },
          label: 'Real Estate',
          icon: 'building-symbolic'
        },
        'Basic Materials' => {
          filter: { sector: 'Basic Materials' },
          label: 'Basic Materials',
          icon: 'emblem-system-symbolic'
        },
        'Communication' => {
          filter: { sector: 'Communication Services' },
          label: 'Communication Services',
          icon: 'phone-symbolic'
        },
        'Utilities' => {
          filter: { sector: 'Utilities' },
          label: 'Utilities',
          icon: 'utilities-symbolic'
        },
        'Others' => {
          filter: :special,
          label: 'Others',
          icon: 'folder-symbolic'
        }
      }.freeze

      attr_reader :current_category, :on_category_changed, :on_counts_updated

      def initialize
        @stocks = {}
        @current_category = 'All'
        @on_category_changed = []
        @on_counts_updated = []
      end

      # Set the current category.
      def current_category=(category)
        if CATEGORIES.key?(category)
          @current_category = category
          notify_category_changed(category)
        end
      end

      # Add a stock to the model.
      def add_stock(stock)
        @stocks[stock.symbol] = {
          symbol: stock.symbol,
          long_name: stock.long_name,
          quote_type: stock.quote_type || 'UNKNOWN',
          sector: stock.sector || 'Unknown',
          industry: stock.industry || 'Unknown',
          stock_obj: stock
        }
        notify_counts_updated
      end

      # Update an existing stock.
      def update_stock(stock)
        if @stocks.key?(stock.symbol)
          @stocks[stock.symbol].merge!(
            long_name: stock.long_name,
            quote_type: stock.quote_type || 'UNKNOWN',
            sector: stock.sector || 'Unknown',
            industry: stock.industry || 'Unknown',
            stock_obj: stock
          )
          notify_counts_updated
        end
      end

      # Remove a stock from the model.
      def remove_stock(symbol)
        if @stocks.delete(symbol)
          notify_counts_updated
        end
      end

      # Remove all stocks.
      def clear_all
        @stocks.clear
        notify_counts_updated
      end

      # Load multiple stocks at once.
      def load_stocks(stocks)
        stocks.each { |stock| add_stock(stock) }
      end

      # Return list of stocks filtered by category.
      def stocks_by_category(category)
        return @stocks.values.map { |d| d[:stock_obj] } if category == 'All'
        return uncategorized_stocks if category == 'Others'

        filter_criteria = CATEGORIES.dig(category, :filter)
        return [] unless filter_criteria

        @stocks.values.select do |data|
          filter_criteria.all? do |key, value|
            data[key] == value
          end
        end.map { |d| d[:stock_obj] }
      end

      # Return stocks that don't fit in any category.
      def uncategorized_stocks
        @stocks.values.reject do |data|
          CATEGORIES.any? do |cat_key, info|
            next true if %w[All Others].include?(cat_key)

            filt = info[:filter]
            next false unless filt

            filt.all? { |key, val| data[key] == val }
          end
        end.map { |d| d[:stock_obj] }
      end

      # Return count of stocks in a category.
      def category_count(category)
        stocks_by_category(category).size
      end

      # Return counts for all categories.
      def all_category_counts
        CATEGORIES.keys.each_with_object({}) do |cat, hash|
          hash[cat] = category_count(cat)
        end
      end

      # Return the primary category of a stock.
      def stock_category(symbol)
        return 'Unknown' unless @stocks.key?(symbol)

        data = @stocks[symbol]
        return 'Cryptocurrency' if data[:quote_type] == 'CRYPTOCURRENCY'

        sector = data[:sector] || 'Unknown'
        CATEGORIES.each do |category, info|
          filt = info[:filter]
          return category if filt.is_a?(Hash) && filt[:sector] == sector
        end

        'Unknown'
      end

      # Check if there are any stocks.
      def has_stocks?
        !@stocks.empty?
      end

      # Return total stock count.
      def stock_count
        @stocks.size
      end

      # Subscribe to category change events.
      def on_category_change(&block)
        @on_category_changed << block
      end

      # Subscribe to counts updated events.
      def on_counts_update(&block)
        @on_counts_updated << block
      end

      private

      def notify_category_changed(category)
        @on_category_changed.each { |callback| callback.call(category) }
      end

      def notify_counts_updated
        @on_counts_updated.each { |callback| callback.call }
      end
    end
  end
end
