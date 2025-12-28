# stock.rb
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
    # Data model to represent a stock.
    # Contains information about price, change, market state, and category.
    class Stock
      attr_accessor :symbol, :long_name, :price, :change, :change_pct,
                    :market_state, :currency, :currency_symbol,
                    :quote_type, :sector, :industry

      # Initialize a Stock.
      #
      # @param symbol [String] Ticker symbol (e.g., 'AAPL', 'PETR4.SA')
      # @param long_name [String] Company full name
      # @param price [Float] Current price
      # @param change [Float] Absolute change
      # @param change_pct [Float] Percentage change (0.05 = 5%)
      # @param market_state [String] Market state ('REGULAR', 'CLOSED', etc)
      # @param currency [String] Currency code (e.g., 'USD', 'BRL')
      # @param currency_symbol [String] Currency symbol (e.g., '$', 'R$')
      # @param quote_type [String] Type (EQUITY, CRYPTOCURRENCY, ETF, etc)
      # @param sector [String] Sector (Technology, Healthcare, etc)
      # @param industry [String] Specific industry
      def initialize(
        symbol: '',
        long_name: '',
        price: 0.0,
        change: 0.0,
        change_pct: 0.0,
        market_state: '',
        currency: '',
        currency_symbol: '',
        quote_type: '',
        sector: '',
        industry: ''
      )
        @symbol = symbol
        @long_name = long_name
        @price = price.to_f
        @change = change.to_f
        @change_pct = change_pct.to_f
        @market_state = market_state
        @currency = currency
        @currency_symbol = currency_symbol
        @quote_type = quote_type
        @sector = sector
        @industry = industry
      end

      # Check if the stock is gaining.
      # @return [Boolean] True if change is positive
      def gaining?
        @change > 0
      end

      # Check if the stock is losing.
      # @return [Boolean] True if change is negative
      def losing?
        @change < 0
      end

      # Check if the market is open.
      # @return [Boolean] True if market is in regular hours
      def market_open?
        @market_state == 'REGULAR'
      end

      # Check if it's a cryptocurrency.
      # @return [Boolean] True if quote_type is CRYPTOCURRENCY
      def cryptocurrency?
        @quote_type == 'CRYPTOCURRENCY'
      end

      # Return formatted percentage change.
      # @return [String] String in format '+5.23%' or '-2.45%'
      def formatted_change_pct
        pct = @change_pct * 100
        sign = pct >= 0 ? '+' : ''
        "#{sign}#{format('%.2f', pct)}%"
      end

      # Convert the Stock to a hash.
      # @return [Hash] Hash with all stock data
      def to_h
        {
          symbol: @symbol,
          long_name: @long_name,
          price: @price,
          change: @change,
          change_pct: @change_pct,
          market_state: @market_state,
          currency: @currency,
          currency_symbol: @currency_symbol,
          quote_type: @quote_type,
          sector: @sector,
          industry: @industry
        }
      end

      # Create a Stock from a hash.
      # @param data [Hash] Hash with stock data
      # @return [Stock] Stock instance
      def self.from_h(data)
        new(
          symbol: data[:symbol] || data['symbol'] || '',
          long_name: data[:long_name] || data['long_name'] || '',
          price: data[:price] || data['price'] || 0.0,
          change: data[:change] || data['change'] || 0.0,
          change_pct: data[:change_pct] || data['change_pct'] || 0.0,
          market_state: data[:market_state] || data['market_state'] || '',
          currency: data[:currency] || data['currency'] || '',
          currency_symbol: data[:currency_symbol] || data['currency_symbol'] || '',
          quote_type: data[:quote_type] || data['quote_type'] || '',
          sector: data[:sector] || data['sector'] || '',
          industry: data[:industry] || data['industry'] || ''
        )
      end

      # String representation of the Stock.
      def to_s
        "#{@symbol} (#{@long_name}): #{@price} #{@currency}"
      end

      # Technical representation of the Stock.
      def inspect
        "Stock(symbol='#{@symbol}', long_name='#{@long_name}', " \
        "price=#{@price}, change=#{@change}, sector='#{@sector}')"
      end
    end
  end
end
