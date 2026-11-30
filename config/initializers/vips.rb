# frozen_string_literal: true

# libvips keeps a cache of recent image operations (up to 100 MB by default).
# That cache is wasted memory for us: every resized image is stored once by
# Active Storage and then served from disk. Turn it off so image resizing
# fits in a 512 MB server.
begin
  require "vips"
  Vips.cache_set_max(0)
  Vips.cache_set_max_mem(0)
rescue LoadError
  # libvips is not installed on this machine; nothing to configure.
end
