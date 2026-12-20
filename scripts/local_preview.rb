#!/usr/bin/env ruby
# frozen_string_literal: true

# ==============================================================================
# Zero-dependency Local Preview Server for this Jekyll site (macOS system Ruby)
#
# Renders `_config.yml`, `_data/*.yml`, `_layouts/`, `_includes/`, and `index.html`
# into `_site/` using standard Ruby stdlib (`yaml`, `webrick`, `cgi`, `fileutils`),
# and automatically rebuilds on every page request during local preview.
#
# Usage:
#   ruby scripts/local_preview.rb --build          # Build _site/ once
#   ruby scripts/local_preview.rb --port 4000      # Build & serve on localhost:4000
# ==============================================================================

require "yaml"
require "cgi"
require "fileutils"
require "webrick"

ROOT = File.expand_path("..", __dir__)
SITE_DIR = File.join(ROOT, "_site")

class MiniLiquid
  TOKEN_RE = /(\{%-?.*?-?%\}|\{\{-?.*?-?\}\})/m

  def initialize(includes_dir:, baseurl: "")
    @includes_dir = includes_dir
    @baseurl = baseurl.to_s.sub(%r{/*$}, "")
  end

  def render(template, context)
    tokens = tokenize(template)
    ast, = parse_nodes(tokens, 0, [])
    eval_nodes(ast, context)
  end

  private

  def tokenize(src)
    src.split(TOKEN_RE).reject(&:empty?).map do |part|
      if part.start_with?("{%") && part.end_with?("%}")
        [:tag, part[2..-3].sub(/^-/, "").sub(/-$/, "").strip]
      elsif part.start_with?("{{") && part.end_with?("}}")
        [:var, part[2..-3].sub(/^-/, "").sub(/-$/, "").strip]
      else
        [:text, part]
      end
    end
  end

  def parse_nodes(tokens, idx, stop_tags)
    nodes = []
    while idx < tokens.length
      type, val = tokens[idx]
      if type == :tag
        cmd = val.split(/\s+/, 2).first
        return [nodes, idx, val] if stop_tags.include?(cmd)

        case cmd
        when "include"
          filename = val.sub(/^include\s+/, "").strip
          nodes << [:include, filename]
          idx += 1
        when "for"
          m = val.match(/^for\s+(\w+)\s+in\s+(.+)$/)
          raise "Invalid for tag: #{val}" unless m

          body, idx, = parse_nodes(tokens, idx + 1, ["endfor"])
          nodes << [:for, m[1], m[2].strip, body]
          idx += 1
        when "if"
          branches = []
          cond = val.sub(/^if\s+/, "").strip
          body, idx, stop_val = parse_nodes(tokens, idx + 1, %w[elsif else endif])
          branches << [cond, body]

          while stop_val && stop_val.start_with?("elsif")
            econd = stop_val.sub(/^elsif\s+/, "").strip
            ebody, idx, stop_val = parse_nodes(tokens, idx + 1, %w[elsif else endif])
            branches << [econd, ebody]
          end

          else_body = nil
          if stop_val && stop_val == "else"
            else_body, idx, = parse_nodes(tokens, idx + 1, ["endif"])
          end

          nodes << [:if, branches, else_body]
          idx += 1
        else
          idx += 1
        end
      else
        nodes << [type, val]
        idx += 1
      end
    end
    [nodes, idx, nil]
  end

  def eval_nodes(nodes, ctx)
    out = +""
    nodes.each do |node|
      case node[0]
      when :text
        out << node[1]
      when :var
        val = eval_var_expr(node[1], ctx)
        out << val.to_s unless val.nil?
      when :include
        inc_path = File.join(@includes_dir, node[1])
        inc_src = File.read(inc_path, encoding: "UTF-8")
        out << render(inc_src, ctx)
      when :for
        var_name, collection_expr, body = node[1], node[2], node[3]
        items = resolve_value(collection_expr, ctx)
        if items.is_a?(Array)
          items.each_with_index do |item, i|
            child_ctx = ctx.merge(
              var_name => item,
              "forloop" => { "index" => i + 1, "index0" => i, "length" => items.length }
            )
            out << eval_nodes(body, child_ctx)
          end
        end
      when :if
        branches, else_body = node[1], node[2]
        matched = false
        branches.each do |cond, body|
          if eval_condition(cond, ctx)
            out << eval_nodes(body, ctx)
            matched = true
            break
          end
        end
        out << eval_nodes(else_body, ctx) if !matched && else_body
      end
    end
    out
  end

  def eval_condition(cond, ctx)
    if (m = cond.match(/^(.+?)\s*(==|!=|>=|<=|>|<)\s*(.+)$/))
      lhs = resolve_value(m[1].strip, ctx)
      rhs = resolve_value(m[3].strip, ctx)
      case m[2]
      when "==" then lhs == rhs
      when "!=" then lhs != rhs
      when ">"  then lhs.to_f > rhs.to_f
      when "<"  then lhs.to_f < rhs.to_f
      when ">=" then lhs.to_f >= rhs.to_f
      when "<=" then lhs.to_f <= rhs.to_f
      end
    else
      v = resolve_value(cond, ctx)
      !(v.nil? || v == false || (v.respond_to?(:empty?) && v.empty?))
    end
  end

  def eval_var_expr(expr, ctx)
    parts = expr.split("|").map(&:strip)
    val = resolve_value(parts.first, ctx)
    parts[1..].each do |flt|
      name, arg = flt.split(":", 2).map(&:strip)
      arg = unquote(arg) if arg
      case name
      when "relative_url"
        s = val.to_s
        val = s.start_with?("/") ? "#{@baseurl}#{s}" : "#{@baseurl}/#{s}"
      when "escape"
        val = CGI.escapeHTML(val.to_s)
      when "downcase"
        val = val.to_s.downcase
      when "size"
        val = val.respond_to?(:length) ? val.length : 0
      when "join"
        val = val.is_a?(Array) ? val.join(arg || ", ") : val.to_s
      end
    end
    val
  end

  def unquote(str)
    return nil if str.nil?

    if (str.start_with?('"') && str.end_with?('"')) || (str.start_with?("'") && str.end_with?("'"))
      str[1..-2]
    else
      str
    end
  end

  def resolve_value(token, ctx)
    return token[1..-2] if (token.start_with?('"') && token.end_with?('"')) || (token.start_with?("'") && token.end_with?("'"))
    return true if token == "true"
    return false if token == "false"
    return token.to_i if token.match?(/^-?\d+$/)

    cur = ctx
    token.split(".").each do |seg|
      if cur.is_a?(Hash)
        cur = cur.key?(seg) ? cur[seg] : cur[seg.to_sym]
      elsif cur.is_a?(Array) && seg == "size"
        cur = cur.length
      else
        return nil
      end
    end
    cur
  end
end

def strip_front_matter(content)
  if content.start_with?("---\n") || content.start_with?("---\r\n")
    parts = content.split(/^---\s*$/, 3)
    if parts.length == 3
      meta = YAML.safe_load(parts[1]) || {}
      return [meta, parts[2]]
    end
  end
  [{}, content]
end

def build_site
  config = YAML.safe_load(File.read(File.join(ROOT, "_config.yml"), encoding: "UTF-8")) || {}
  data = {}
  Dir.glob(File.join(ROOT, "_data", "*.{yml,yaml}")).sort.each do |file|
    key = File.basename(file, File.extname(file))
    data[key] = YAML.safe_load(File.read(file, encoding: "UTF-8"))
  end
  site = config.merge("data" => data)

  FileUtils.rm_rf(SITE_DIR)
  FileUtils.mkdir_p(SITE_DIR)

  # Copy static assets
  assets_src = File.join(ROOT, "assets")
  FileUtils.cp_r(assets_src, File.join(SITE_DIR, "assets")) if Dir.exist?(assets_src)

  engine = MiniLiquid.new(
    includes_dir: File.join(ROOT, "_includes"),
    baseurl: config["baseurl"].to_s
  )

  # Render index.html through layout
  index_raw = File.read(File.join(ROOT, "index.html"), encoding: "UTF-8")
  page_meta, page_body = strip_front_matter(index_raw)
  ctx = { "site" => site, "page" => page_meta }
  rendered_body = engine.render(page_body, ctx)

  layout_name = page_meta["layout"]
  final_html = if layout_name
                 layout_raw = File.read(File.join(ROOT, "_layouts", "#{layout_name}.html"), encoding: "UTF-8")
                 _, layout_body = strip_front_matter(layout_raw)
                 engine.render(layout_body, ctx.merge("content" => rendered_body))
               else
                 rendered_body
               end

  File.write(File.join(SITE_DIR, "index.html"), final_html, encoding: "UTF-8")
  final_html
end

if ARGV.include?("--build")
  html = build_site
  leftover = html.scan(/\{\{|\{%/)
  if leftover.empty?
    puts "Built _site/index.html cleanly (#{html.bytesize} bytes, 0 unrendered tags)."
  else
    warn "WARNING: Found #{leftover.size} unrendered Liquid tags!"
    exit 1
  end
  exit 0
end

port_idx = ARGV.index("--port")
port = port_idx ? ARGV[port_idx + 1].to_i : 4000

build_site
puts "Local preview server running at http://127.0.0.1:#{port}/ (auto-rebuilds on refresh)"

server = WEBrick::HTTPServer.new(
  Port: port,
  BindAddress: "127.0.0.1",
  DocumentRoot: SITE_DIR,
  Logger: WEBrick::Log.new($stderr, WEBrick::Log::WARN),
  AccessLog: []
)

server.mount_proc("/") do |req, res|
  path = req.path
  if path == "/" || path == "/index.html"
    build_site
    res.status = 200
    res["Content-Type"] = "text/html; charset=utf-8"
    res.body = File.read(File.join(SITE_DIR, "index.html"), encoding: "UTF-8")
  else
    rel = path.sub(%r{^/}, "")
    file_path = File.expand_path(rel, SITE_DIR)
    if file_path.start_with?(SITE_DIR) && File.file?(file_path)
      ext = File.extname(file_path).downcase
      mime = {
        ".css" => "text/css; charset=utf-8",
        ".js"  => "application/javascript; charset=utf-8",
        ".svg" => "image/svg+xml",
        ".png" => "image/png",
        ".jpg" => "image/jpeg",
        ".jpeg" => "image/jpeg",
        ".webp" => "image/webp",
        ".woff2" => "font/woff2",
        ".pdf" => "application/pdf",
        ".html" => "text/html; charset=utf-8"
      }[ext] || "application/octet-stream"
      res.status = 200
      res["Content-Type"] = mime
      res.body = File.binread(file_path)
    else
      res.status = 404
      res["Content-Type"] = "text/plain"
      res.body = "Not Found: #{path}"
    end
  end
end

trap("INT") { server.shutdown }
trap("TERM") { server.shutdown }
server.start
