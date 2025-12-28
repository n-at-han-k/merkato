# yahoo_request.rb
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

require 'faraday'
require 'faraday/retry'
require 'json'
require 'concurrent'

module Merkato
  module Managers
    # Class responsible for making requests to the Yahoo Finance API.
    # Supports parallel requests with batch control.
    class YahooRequest
      DEFAULT_BATCH_SIZE = 1
      DEFAULT_MAX_WORKERS = 15
      MIN_BATCH_SIZE = 1
      MIN_MAX_WORKERS = 1

      YAHOO_API_URL = 'https://query1.finance.yahoo.com/v7/finance/quote'

      attr_reader :batch_size, :max_workers

      # Initialize YahooRequest with concurrency support.
      #
      # @param batch_size [Integer] Number of symbols per request (default: 1)
      # @param max_workers [Integer] Maximum number of parallel threads (default: 15)
      def initialize(batch_size: DEFAULT_BATCH_SIZE, max_workers: DEFAULT_MAX_WORKERS)
        @batch_size = [MIN_BATCH_SIZE, batch_size].max
        @max_workers = [MIN_MAX_WORKERS, max_workers].max
        @mutex = Mutex.new
        @connection = build_connection
      end

      # Fetch information for multiple symbols concurrently.
      #
      # @param symbols [Array<String>] List of symbols to fetch
      # @return [Array] Tuple (results hash, errors array)
      def fetch(symbols)
        return [{}, ['EMPTY_LIST']] if symbols.nil? || symbols.empty?

        batches = split_into_batches(symbols)
        results = {}
        errors = []

        # Create a thread pool
        pool = Concurrent::FixedThreadPool.new(@max_workers)

        # Process batches in parallel
        futures = batches.map do |batch|
          Concurrent::Future.execute(executor: pool) do
            fetch_batch(batch)
          end
        end

        # Collect results
        futures.each do |future|
          batch_results, batch_errors = future.value
          @mutex.synchronize do
            results.merge!(batch_results)
            errors.concat(batch_errors)
          end
        end

        pool.shutdown
        pool.wait_for_termination(30)

        [results, errors]
      end

      # Configure batch size.
      def batch_size=(size)
        @batch_size = [MIN_BATCH_SIZE, size].max
      end

      # Configure maximum workers.
      def max_workers=(workers)
        @max_workers = [MIN_MAX_WORKERS, workers].max
      end

      private

      def build_connection
        Faraday.new(url: YAHOO_API_URL) do |f|
          f.request :retry, max: 3, interval: 0.5, backoff_factor: 2
          f.headers['User-Agent'] = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
          f.adapter Faraday.default_adapter
        end
      end

      def fetch_batch(symbols_batch)
        batch_results = {}
        batch_errors = []

        begin
          symbols_str = symbols_batch.join(',')
          response = @connection.get('', { symbols: symbols_str })

          if response.success?
            data = JSON.parse(response.body)
            quotes = data.dig('quoteResponse', 'result') || []

            symbols_batch.each do |symbol|
              quote = quotes.find { |q| q['symbol'] == symbol }
              if quote && valid_response?(quote)
                stock = create_stock_from_data(symbol, quote)
                batch_results[symbol] = stock
              else
                batch_errors << symbol
              end
            end
          else
            batch_errors.concat(symbols_batch)
          end
        rescue StandardError => e
          warn "Error fetching batch #{symbols_batch}: #{e.message}"
          batch_errors.concat(symbols_batch)
        end

        [batch_results, batch_errors]
      end

      def valid_response?(data)
        return false unless data.is_a?(Hash)
        return false if data['regularMarketPrice'].nil?
        return false if data['longName'].nil? && data['shortName'].nil?

        true
      end

      def create_stock_from_data(symbol, data)
        Models::Stock.new(
          symbol: symbol,
          long_name: data['longName'] || data['shortName'] || symbol,
          price: data['regularMarketPrice'] || 0.0,
          change: data['regularMarketChange'] || 0.0,
          change_pct: data['regularMarketChangePercent'] ? data['regularMarketChangePercent'] / 100.0 : 0.0,
          currency: data['currency'] || 'USD',
          currency_symbol: data['currencySymbol'] || '$',
          market_state: data['marketState'] || 'CLOSED',
          quote_type: data['quoteType'] || 'EQUITY',
          sector: data['sector'] || '',
          industry: data['industry'] || ''
        )
      end

      def split_into_batches(symbols)
        symbols.each_slice(@batch_size).to_a
      end
    end
  end
end
