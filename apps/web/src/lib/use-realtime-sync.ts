"use client";

import * as React from "react";
import { supabase } from "@/lib/supabase";

/**
 * Subscribes to Supabase Realtime `postgres_changes` for the given tables
 * and triggers `onSync` (debounced) whenever any change occurs from mobile or web.
 */
export function useRealtimeSync(
  tables: string[],
  onSync: () => void,
  enabled = true
) {
  const onSyncRef = React.useRef(onSync);
  onSyncRef.current = onSync;

  const tablesKey = tables.join(",");

  React.useEffect(() => {
    if (!enabled || tables.length === 0) return;

    let timer: ReturnType<typeof setTimeout> | null = null;
    const triggerSync = () => {
      if (timer) clearTimeout(timer);
      timer = setTimeout(() => {
        onSyncRef.current();
      }, 300);
    };

    const channelName = `bk-realtime-${tables.join("-").toLowerCase()}`;
    const channel = supabase.channel(channelName);

    tables.forEach((table) => {
      channel.on(
        "postgres_changes",
        { event: "*", schema: "public", table },
        () => {
          triggerSync();
        }
      );
    });

    channel.subscribe();

    return () => {
      if (timer) clearTimeout(timer);
      supabase.removeChannel(channel);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [tablesKey, enabled]);
}
