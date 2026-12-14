"use client";

import React from "react";
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
} from "recharts";

interface RevenueChartProps {
  data: { month: string; revenue: number; expenses: number }[];
}

export default function RevenueChart({ data }: RevenueChartProps) {
  if (!data || data.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center py-20 text-muted-foreground text-xs font-medium">
        No financial transaction history available in database.
      </div>
    );
  }

  return (
    <ResponsiveContainer width="100%" height={270}>
      <BarChart data={data} margin={{ top: 12, right: 8, left: -12, bottom: 0 }} barGap={4}>
        <CartesianGrid
          strokeDasharray="3 3"
          vertical={false}
          stroke="currentColor"
          className="text-border"
          opacity={0.7}
        />
        <XAxis
          dataKey="month"
          stroke="currentColor"
          className="text-muted-foreground font-medium"
          fontSize={11}
          tickLine={false}
          axisLine={false}
        />
        <YAxis
          stroke="currentColor"
          className="text-muted-foreground font-medium tabular-nums"
          fontSize={11}
          tickLine={false}
          axisLine={false}
          tickFormatter={(v) => `₹${(v / 1000).toFixed(0)}k`}
        />
        <Tooltip
          cursor={{ fill: "rgba(148, 163, 184, 0.08)" }}
          content={({ active, payload, label }: any) => {
            if (active && payload && payload.length) {
              return (
                <div className="bg-popover text-popover-foreground border border-border p-3 rounded-xl shadow-lg text-xs space-y-2 pointer-events-none min-w-[175px] z-50">
                  <div className="flex items-center justify-between border-b border-border pb-1.5">
                    <span className="font-semibold text-foreground">{label}</span>
                    <span className="text-[11px] text-amber-600 dark:text-amber-400 font-medium">
                      Financials
                    </span>
                  </div>
                  <div className="space-y-1.5">
                    {payload.map((entry: any, index: number) => {
                      const valNum = Number(entry.value || 0);
                      const formattedVal =
                        valNum >= 100000
                          ? `₹${(valNum / 100000).toFixed(2)} L`
                          : `₹${valNum.toLocaleString("en-IN")}`;

                      return (
                        <div key={`item-${index}`} className="flex items-center justify-between gap-4">
                          <span className="flex items-center gap-1.5 font-medium text-muted-foreground">
                            <span
                              className="w-2 h-2 rounded-full shrink-0"
                              style={{ backgroundColor: entry.color }}
                            />
                            {entry.name || (entry.dataKey === "revenue" ? "Sales" : "Collections")}
                          </span>
                          <span className="text-foreground font-semibold tabular-nums">
                            {formattedVal}
                          </span>
                        </div>
                      );
                    })}
                  </div>
                </div>
              );
            }
            return null;
          }}
        />
        <Bar dataKey="revenue" name="Sales" fill="#1d4ed8" radius={[4, 4, 0, 0]} maxBarSize={36} />
        <Bar dataKey="expenses" name="Collections" fill="#d97706" radius={[4, 4, 0, 0]} maxBarSize={36} />
      </BarChart>
    </ResponsiveContainer>
  );
}
