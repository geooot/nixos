lib: hostName:

let
  panel = id: title: unit: expr: legendFormat: {
    inherit id title;
    type = "timeseries";
    datasource = {
      type = "prometheus";
      uid = "prometheus";
    };
    fieldConfig.defaults = {
      inherit unit;
      min = 0;
    };
    targets = [
      {
        inherit expr legendFormat;
        refId = "A";
      }
    ];
  };
  logPanel =
    type: id: title: unit: expr: legendFormat:
    (panel id title unit expr legendFormat)
    // {
      inherit type;
      datasource = {
        type = "loki";
        uid = "loki";
      };
      targets = [
        {
          inherit expr legendFormat;
          queryType = if type == "bargauge" then "instant" else "range";
          refId = "A";
        }
      ];
    };
  statusPanel =
    id: title: expr: legend:
    lib.recursiveUpdate (panel id title "short" expr legend) {
      type = "stat";
      options = {
        colorMode = "background";
        graphMode = "none";
        textMode = "value_and_name";
        reduceOptions.calcs = [ "lastNotNull" ];
      };
      fieldConfig.defaults.mappings = [
        {
          type = "value";
          options = {
            "0".text = "Down";
            "1".text = "Up";
          };
        }
      ];
      fieldConfig.defaults.thresholds = {
        mode = "absolute";
        steps = [
          {
            value = null;
            color = "red";
          }
          {
            value = 1;
            color = "green";
          }
        ];
      };
    };
  dashboard = uid: panels: {
    inherit uid;
    title = titles.${uid};
    schemaVersion = 39;
    refresh = "30s";
    time = {
      from = "now-6h";
      to = "now";
    };
    links = lib.mapAttrsToList (linkUid: linkTitle: {
      type = "link";
      title = linkTitle;
      url = "/d/${linkUid}";
      keepTime = true;
    }) (builtins.removeAttrs titles [ uid ]);
    panels = lib.imap0 (
      index: item:
      item
      // {
        gridPos = {
          w = if item.type == "logs" then 24 else 12;
          h = 8;
          x = 12 * (lib.mod index 2);
          y = 8 * (builtins.div index 2);
        };
      }
    ) panels;
  };
  titles = {
    homelab-host = "${hostName} overview";
    homelab-caddy = "Caddy";
    homelab-habit = "Habit";
    homelab-media = "Media";
  };
in
{
  host = dashboard "homelab-host" [
    (panel 1 "CPU usage" "percent"
      ''100 * (1 - avg(rate(node_cpu_seconds_total{mode="idle"}[$__rate_interval])))''
      "CPU"
    )
    (panel 2 "Memory usage" "percent"
      "100 * (1 - node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)"
      "RAM"
    )
    (panel 3 "Filesystem usage" "percent"
      ''100 * (1 - node_filesystem_avail_bytes{device=~"/dev/.+",fstype!="squashfs"} / node_filesystem_size_bytes)''
      "{{mountpoint}}"
    )
    (panel 4 "Scrape health" "short" "min by (job) (up)" "{{job}}")
    (panel 5 "Network received" "Bps"
      ''rate(node_network_receive_bytes_total{device!="lo"}[$__rate_interval])''
      "{{device}}"
    )
    (panel 6 "Network sent" "Bps"
      ''rate(node_network_transmit_bytes_total{device!="lo"}[$__rate_interval])''
      "{{device}}"
    )
    (statusPanel 7 "HTTP health"
      ''probe_success{job="homelab"} or on(instance) (up{job="homelab"} * 0)''
      "{{instance}}"
    )
    (panel 8 "Backend response time" "s" ''probe_duration_seconds{job="homelab"}'' "{{instance}}")
    (statusPanel 13 "Systemd services" ''node_systemd_unit_state{state="active"}'' "{{name}}")
    (panel 14 "Automatic restarts in the last hour" "short"
      "increase(node_systemd_service_restart_total[1h])"
      "{{name}}"
    )
  ];
  caddy = dashboard "homelab-caddy" [
    (panel 9 "Caddy requests" "reqps"
      ''sum by (host) (rate(caddy_http_requests_total{handler="subroute"}[$__rate_interval]))''
      "{{host}}"
    )
    (panel 10 "Caddy request duration · p95" "s"
      ''histogram_quantile(0.95, sum by (host, le) (rate(caddy_http_request_duration_seconds_bucket{handler="subroute"}[$__rate_interval])))''
      "{{host}}"
    )
    (panel 11 "Caddy 4xx and 5xx responses" "reqps"
      ''sum by (host, code) (rate(caddy_http_request_duration_seconds_count{handler="subroute",code=~"[45].."}[$__rate_interval])) or vector(0)''
      "{{host}} {{code}}"
    )
    (panel 12 "Caddy response traffic" "Bps"
      ''sum by (host) (rate(caddy_http_response_size_bytes_sum{handler="subroute"}[$__rate_interval]))''
      "{{host}}"
    )
    (logPanel "bargauge" 15 "Most requested public routes" "short"
      ''topk(12, sum by (host, route) (count_over_time({job="caddy_public"}[$__range])))''
      "{{host}} · {{route}}"
    )
    (panel 16 "Public requests per second" "reqps"
      "sum by (host, route) (rate(caddy_public_requests_total[5m]))"
      "{{host}} · {{route}}"
    )
    (logPanel "timeseries" 17 "Public responses by status · 5 min" "short"
      ''sum by (host, route, status) (count_over_time({job="caddy_public"}[5m]))''
      "{{host}} · {{route}} · {{status}}"
    )
    (logPanel "timeseries" 18 "Public route duration · p95" "s"
      ''quantile_over_time(0.95, {job="caddy_public"} | json | unwrap duration | __error__="" [5m]) by (host, route)''
      "{{host}} · {{route}}"
    )
    (logPanel "timeseries" 19 "Public response traffic" "Bps"
      ''sum by (host, route) (rate({job="caddy_public"} | json | unwrap size | __error__="" [5m]))''
      "{{host}} · {{route}}"
    )
    (logPanel "timeseries" 20 "404s and common scanner paths · 5 min" "short"
      ''sum by (host, route) (count_over_time({job="caddy_public"} | status="404" or route="scanner" [5m]))''
      "{{host}} · {{route}}"
    )
    (logPanel "logs" 21 "Recent public requests" "short"
      ''{job="caddy_public"} | json | line_format "{{.host}} {{.method}} {{.route}} · {{.status}} · {{.duration}}s · {{.size}} B"''
      ""
    )
  ];
  habit = dashboard "homelab-habit" [
    (statusPanel 1 "HTTP reachability"
      ''probe_success{job="homelab",instance="habit"} or on(instance) (up{job="homelab",instance="habit"} * 0)''
      "Habit"
    )
    (statusPanel 2 "Telemetry received in the last 2 minutes"
      ''(count_over_time(process_memory_usage_bytes{job=~"habit-server|habit-peer"}[2m]) > bool 0) or label_replace(vector(0), "job", "habit-server", "", "") or label_replace(vector(0), "job", "habit-peer", "", "")''
      "{{job}}"
    )
    (panel 3 "WebSocket messages · 5 min rate" "suffix:msg/s"
      ''rate(habit_websocket_messages_total{job="habit-server"}[5m])''
      "{{channel}} · {{direction}}"
    )
    (panel 4 "WebSocket payload throughput · 5 min rate" "Bps"
      ''rate(habit_websocket_bytes_total{job="habit-server"}[5m])''
      "{{channel}} · {{direction}}"
    )
    (panel 5 "Open WebSocket connections" "short"
      ''habit_websocket_connections{job="habit-server"}''
      "{{channel}}"
    )
    (panel 6 "WebSocket payload size · p95" "bytes"
      ''histogram_quantile(0.95, sum by (le, channel, direction) (rate(habit_websocket_message_size_bytes_bucket{job="habit-server"}[5m])))''
      "{{channel}} · {{direction}}"
    )
    (panel 7 "WebSocket errors · last 5 min" "short"
      ''increase(habit_websocket_errors_total{job="habit-server"}[5m]) or on() (0 * process_memory_usage_bytes{job="habit-server"})''
      "{{channel}} · {{error_type}} · {{direction}}"
    )
    (panel 8 "WebSocket upgrades by HTTP status · last 5 min" "short"
      ''increase(habit_signal_upgrades_total{job="habit-server"}[5m])''
      "HTTP {{http_response_status_code}}"
    )
    (panel 9 "HTTP requests · 5 min rate" "reqps"
      ''sum by (job, http_route) (rate(http_server_request_duration_seconds_count{job=~"habit-server|habit-peer"}[5m]))''
      "{{job}} · {{http_route}}"
    )
    (panel 10 "HTTP duration · p95" "s"
      ''histogram_quantile(0.95, sum by (le, job, http_route) (rate(http_server_request_duration_seconds_bucket{job=~"habit-server|habit-peer"}[5m])))''
      "{{job}} · {{http_route}}"
    )
    (panel 11 "HTTP 4xx and 5xx responses · last 5 min" "short"
      ''sum by (job, http_response_status_code) (increase(http_server_request_duration_seconds_count{job=~"habit-server|habit-peer",http_response_status_code=~"[45].."}[5m])) or on(job) (0 * process_memory_usage_bytes{job=~"habit-server|habit-peer"})''
      "{{job}} · {{http_response_status_code}}"
    )
    (panel 12 "HTTP requests in progress" "short"
      ''sum by (job) (http_server_active_requests{job=~"habit-server|habit-peer"})''
      "{{job}}"
    )
    (panel 13 "CPU use · 5 min average" "suffix:cores"
      ''rate(process_cpu_time_seconds_total{job=~"habit-server|habit-peer"}[5m])''
      "{{job}}"
    )
    (panel 14 "Resident memory" "bytes"
      ''process_memory_usage_bytes{job=~"habit-server|habit-peer"}''
      "{{job}}"
    )
    (panel 15 "Event loop delay · p99" "s"
      ''nodejs_eventloop_delay_p99_seconds{job=~"habit-server|habit-peer"}''
      "{{job}}"
    )
    (panel 16 "Active operations" "short"
      ''habit_operation_active{job=~"habit-server|habit-peer"}''
      "{{job}} · {{operation}}"
    )
    (panel 17 "Operation outcomes · last 5 min" "short"
      ''increase(habit_operation_duration_seconds_count{job=~"habit-server|habit-peer"}[5m])''
      "{{operation}} · {{outcome}}"
    )
    (panel 18 "Operation duration · p95" "s"
      ''histogram_quantile(0.95, sum by (le, operation) (rate(habit_operation_duration_seconds_bucket{job=~"habit-server|habit-peer"}[5m])))''
      "{{operation}}"
    )
    (panel 19 "Peer connection retries · last 5 min" "short"
      ''increase(habit_peer_connect_retries_total{job="habit-peer"}[5m]) or on() (0 * process_memory_usage_bytes{job="habit-peer"})''
      "{{operation}}"
    )
    (panel 20 "Agent sessions" "short"
      ''habit_agent_sessions{job="habit-server"} or on() (0 * process_memory_usage_bytes{job="habit-server"})''
      "Sessions"
    )
  ];
  media = dashboard "homelab-media" [
    (statusPanel 1 "Media exporters" ''up{job="media"}'' "{{instance}}")
    (panel 2 "Media storage available" "bytes" ''node_filesystem_avail_bytes{mountpoint="/dosa/media"}''
      "Free"
    )
    (panel 3 "Jellyfin playback" "short" "jellyfin_streams" "{{method}}")
    (panel 4 "Jellyfin library" "short" "jellyfin_library_items" "{{kind}}")
    (panel 5 "Deluge download speed" "Bps" "rate(deluge_libtorrent_net_recv_payload_bytes_total[5m])"
      "Download"
    )
    (panel 6 "Deluge upload speed" "Bps" "rate(deluge_libtorrent_net_sent_payload_bytes_total[5m])"
      "Upload"
    )
    (panel 7 "Deluge torrents by state" "short"
      ''deluge_torrents{state=~"downloading|seeding|checking|queued|paused|error"}''
      "{{state}}"
    )
    (panel 8 "Deluge connected peers" "short" "deluge_libtorrent_peer_num_peers_connected" "Peers")
    (panel 9 "Downloads in queue" "short"
      ''sum by (instance) ({__name__=~"(sonarr|radarr|readarr)_queue_total"}) or on(instance) (max by (instance) ({__name__=~"(sonarr|radarr|readarr)_system_status"} == 1) * 0)''
      "{{instance}}"
    )
    (panel 10 "Application health issues" "short"
      ''sum by (instance) ({__name__=~".+arr_system_health_issues"}) or on(instance) (max by (instance) ({__name__=~".+arr_system_status"} == 1) * 0)''
      "{{instance}}"
    )
    (panel 11 "Downloaded episodes, movies and books" "short"
      ''{__name__=~"sonarr_episode_downloaded_total|radarr_movie_downloaded_total|readarr_book_downloaded_total"}''
      "{{instance}}"
    )
    (panel 12 "Missing episodes, movies and books" "short"
      ''{__name__=~"sonarr_episode_missing_total|radarr_movie_missing_total|readarr_book_missing_total"}''
      "{{instance}}"
    )
    (panel 13 "Prowlarr enabled indexers" "short" "prowlarr_indexer_enabled_total" "Enabled")
    (panel 14 "Prowlarr unavailable indexers" "short"
      "sum(prowlarr_indexer_unavailable) or (max(prowlarr_system_status) == 1) * 0"
      "Unavailable"
    )
  ];
}
