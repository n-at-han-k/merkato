# merkato.rb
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

require 'gtk4'
require 'adwaita'

module Merkato
  VERSION = '0.2.2.u20251211'
  APP_ID = 'com.ekonomikas.merkato'

  class << self
    def root
      @root ||= File.expand_path('..', __dir__)
    end

    def lib_path
      @lib_path ||= File.join(root, 'lib')
    end

    def data_path
      @data_path ||= File.join(root, 'data')
    end
  end
end

# Load models
require_relative 'merkato/models/stock'
require_relative 'merkato/models/alert'
require_relative 'merkato/models/category_model'

# Load managers
require_relative 'merkato/managers/watchlist_manager'
require_relative 'merkato/managers/alert_manager'
require_relative 'merkato/managers/yahoo_request'

# Load controllers
require_relative 'merkato/controllers/stock_controller'

# Load views
require_relative 'merkato/views/search_stock'
require_relative 'merkato/views/list_stock'
require_relative 'merkato/views/heatmap_view'
require_relative 'merkato/views/alerts_view'
require_relative 'merkato/views/alert_dialog'

# Load application
require_relative 'merkato/application'
require_relative 'merkato/window'
