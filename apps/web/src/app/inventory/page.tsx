"use client";

import * as React from "react";
import { Navigation } from "@/components/navigation";
import { useRealtimeSync } from "@/lib/use-realtime-sync";
import { Card, CardHeader, CardTitle, CardContent } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Badge } from "@/components/ui/badge";
import {
  Package,
  Plus,
  ArrowDown,
  ArrowUp,
  AlertTriangle,
  History,
  Loader2,
  RefreshCw,
  MapPin,
  Search,
  Wrench,
  Send,
  Sparkles,
  X,
} from "lucide-react";

interface Product {
  id: string;
  name: string;
  description: string | null;
  hsnCode: string | null;
  gstPercent: number;
  unit: string;
  price: number;
  stockQty: number;
  minStock: number;
  category: string | null;
}

interface StockMovement {
  id: string;
  productId: string;
  type: "IN" | "OUT" | "ADJUSTMENT" | "OPENING";
  qty: number;
  reason: string | null;
  createdAt: string;
}

interface SiteItem {
  id: string;
  name: string;
  location: string | null;
  contract?: { name: string; contractNumber: string };
}

interface SiteAllocation {
  id: string;
  siteId: string;
  productId: string;
  qty: number;
  reason: string | null;
  approvalStatus: "PENDING" | "APPROVED" | "REJECTED";
  createdByName: string;
  createdAt: string;
  product?: Product;
  site?: SiteItem;
}

const CATEGORIES = [
  "All",
  "Welding Machines",
  "Cutters & Grinders",
  "Gas & Cylinders",
  "Welding Rods & Consumables",
  "Rigging & Safety",
  "Pipes & Fittings",
] as const;

const PIPELINE_STARTER_CATALOG = [
  { name: "Arc Welding Machine (400A Inverter)", category: "Welding Machines", unit: "Nos", price: 18500, stockQty: 6, minStock: 2, hsnCode: "8515", gstPercent: 18 },
  { name: "TIG Welding Machine (315A)", category: "Welding Machines", unit: "Nos", price: 32000, stockQty: 3, minStock: 1, hsnCode: "8515", gstPercent: 18 },
  { name: "MIG / CO2 Welding Machine", category: "Welding Machines", unit: "Nos", price: 45000, stockQty: 2, minStock: 1, hsnCode: "8515", gstPercent: 18 },
  { name: "Angle Grinder AG4 (4-inch)", category: "Cutters & Grinders", unit: "Nos", price: 2400, stockQty: 12, minStock: 4, hsnCode: "8467", gstPercent: 18 },
  { name: "Heavy Angle Grinder AG7 (7-inch)", category: "Cutters & Grinders", unit: "Nos", price: 5800, stockQty: 6, minStock: 2, hsnCode: "8467", gstPercent: 18 },
  { name: "Cut-Off Chop Saw Machine (14-inch)", category: "Cutters & Grinders", unit: "Nos", price: 9500, stockQty: 4, minStock: 1, hsnCode: "8467", gstPercent: 18 },
  { name: "Gas Cutting Torch & Pug Machine Set", category: "Cutters & Grinders", unit: "Set", price: 14500, stockQty: 3, minStock: 1, hsnCode: "8468", gstPercent: 18 },
  { name: "Oxygen Gas Cylinder (7m3)", category: "Gas & Cylinders", unit: "Nos", price: 850, stockQty: 15, minStock: 5, hsnCode: "2804", gstPercent: 18 },
  { name: "DA / Acetylene Gas Cylinder", category: "Gas & Cylinders", unit: "Nos", price: 1800, stockQty: 8, minStock: 3, hsnCode: "2901", gstPercent: 18 },
  { name: "Argon Gas Cylinder (TIG Shielding)", category: "Gas & Cylinders", unit: "Nos", price: 2200, stockQty: 10, minStock: 3, hsnCode: "2804", gstPercent: 18 },
  { name: "Commercial LPG Cylinder", category: "Gas & Cylinders", unit: "Nos", price: 1950, stockQty: 6, minStock: 2, hsnCode: "2711", gstPercent: 5 },
  { name: "Welding Electrode E7018 (3.15mm)", category: "Welding Rods & Consumables", unit: "Box", price: 650, stockQty: 40, minStock: 10, hsnCode: "8311", gstPercent: 18 },
  { name: "Welding Electrode E6013 (3.15mm)", category: "Welding Rods & Consumables", unit: "Box", price: 480, stockQty: 50, minStock: 15, hsnCode: "8311", gstPercent: 18 },
  { name: "Cutting Wheel (4-inch)", category: "Welding Rods & Consumables", unit: "Nos", price: 28, stockQty: 200, minStock: 50, hsnCode: "6804", gstPercent: 18 },
  { name: "Grinding Wheel (4-inch / 7-inch)", category: "Welding Rods & Consumables", unit: "Nos", price: 65, stockQty: 100, minStock: 25, hsnCode: "6804", gstPercent: 18 },
  { name: "Chain Pulley Block (3 Ton)", category: "Rigging & Safety", unit: "Nos", price: 6800, stockQty: 4, minStock: 1, hsnCode: "8425", gstPercent: 18 },
  { name: "Full Body Safety Harness & Helmet Kit", category: "Rigging & Safety", unit: "Set", price: 1450, stockQty: 25, minStock: 8, hsnCode: "6307", gstPercent: 18 },
];

function formatNumber(val: number) {
  return val.toLocaleString("en-IN", { minimumFractionDigits: 0, maximumFractionDigits: 2 });
}

export default function InventoryPage() {
  const [products, setProducts] = React.useState<Product[]>([]);
  const [allocations, setAllocations] = React.useState<SiteAllocation[]>([]);
  const [sites, setSites] = React.useState<SiteItem[]>([]);
  const [selectedProductId, setSelectedProductId] = React.useState<string>("");
  const [movements, setMovements] = React.useState<StockMovement[]>([]);
  const [activeTab, setActiveTab] = React.useState<"stock" | "allocations">("stock");
  const [categoryFilter, setCategoryFilter] = React.useState<string>("All");
  const [siteFilter, setSiteFilter] = React.useState<string>("");
  const [search, setSearch] = React.useState<string>("");

  const [isLoading, setIsLoading] = React.useState(true);
  const [isMovementsLoading, setIsMovementsLoading] = React.useState(false);
  const [isModalOpen, setIsModalOpen] = React.useState(false);
  const [isAddModalOpen, setIsAddModalOpen] = React.useState(false);
  const [isAllocateModalOpen, setIsAllocateModalOpen] = React.useState(false);
  const [isSeeding, setIsSeeding] = React.useState(false);

  // Stock Adjustment Form
  const [adjustType, setAdjustType] = React.useState<"IN" | "OUT" | "ADJUSTMENT">("IN");
  const [adjustQty, setAdjustQty] = React.useState<number>(0);
  const [adjustReason, setAdjustReason] = React.useState("");
  const [isSubmitting, setIsSubmitting] = React.useState(false);

  // Add Equipment / Item Form
  const [newItem, setNewItem] = React.useState({
    name: "",
    category: "Welding Machines",
    unit: "Nos",
    price: 0,
    stockQty: 1,
    minStock: 1,
    hsnCode: "",
    gstPercent: 18,
  });

  // Allocate to Site Form
  const [allocForm, setAllocForm] = React.useState({
    siteId: "",
    productId: "",
    qty: 1,
    reason: "",
  });

  const fetchInventory = React.useCallback(async () => {
    try {
      const [prodRes, allocRes] = await Promise.all([
        fetch("/api/products"),
        fetch("/api/inventory/allocate"),
      ]);
      const prodJson = await prodRes.json();
      const allocJson = await allocRes.json();

      setProducts(Array.isArray(prodJson) ? prodJson : prodJson.data || []);
      if (allocRes.ok) {
        setAllocations(Array.isArray(allocJson.allocations) ? allocJson.allocations : []);
        setSites(Array.isArray(allocJson.sites) ? allocJson.sites : []);
      }
    } catch (err) {
      console.error(err);
    } finally {
      setIsLoading(false);
    }
  }, []);

  React.useEffect(() => {
    fetchInventory();
  }, [fetchInventory]);

  useRealtimeSync(["Product", "StockMovement", "MaterialIssue", "Site"], fetchInventory);

  const loadMovements = async (pId: string) => {
    if (!pId) return;
    setIsMovementsLoading(true);
    try {
      const res = await fetch(`/api/products/${pId}/stock`);
      const json = await res.json();
      setMovements(Array.isArray(json) ? json : []);
    } catch (err) {
      console.error(err);
    } finally {
      setIsMovementsLoading(false);
    }
  };

  const handleAdjustStock = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedProductId || adjustQty <= 0) return;
    setIsSubmitting(true);
    try {
      const res = await fetch(`/api/products/${selectedProductId}/stock`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          type: adjustType,
          qty: adjustQty,
          reason: adjustReason,
        }),
      });
      if (res.ok) {
        setIsModalOpen(false);
        setAdjustQty(0);
        setAdjustReason("");
        fetchInventory();
        loadMovements(selectedProductId);
      } else {
        const json = await res.json();
        alert(json.error || "Adjustment failed");
      }
    } catch (err) {
      console.error(err);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleAddProduct = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!newItem.name.trim()) return;
    setIsSubmitting(true);
    try {
      const res = await fetch("/api/products", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(newItem),
      });
      if (res.ok) {
        setIsAddModalOpen(false);
        setNewItem({
          name: "",
          category: "Welding Machines",
          unit: "Nos",
          price: 0,
          stockQty: 1,
          minStock: 1,
          hsnCode: "",
          gstPercent: 18,
        });
        fetchInventory();
      } else {
        const json = await res.json();
        alert(json.error ? JSON.stringify(json.error) : "Failed to add item");
      }
    } catch (err) {
      console.error(err);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleAllocateToSite = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!allocForm.siteId || !allocForm.productId || allocForm.qty <= 0) return;
    setIsSubmitting(true);
    try {
      const res = await fetch("/api/inventory/allocate", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(allocForm),
      });
      const json = await res.json();
      if (res.ok) {
        setIsAllocateModalOpen(false);
        setAllocForm({ siteId: sites[0]?.id || "", productId: products[0]?.id || "", qty: 1, reason: "" });
        fetchInventory();
        if (selectedProductId === allocForm.productId) {
          loadMovements(selectedProductId);
        }
      } else {
        alert(json.error || "Allocation failed");
      }
    } catch (err) {
      console.error(err);
    } finally {
      setIsSubmitting(false);
    }
  };

  const handleLoadPipelineCatalog = async () => {
    setIsSeeding(true);
    try {
      const existingNames = new Set(products.map((p) => p.name.toLowerCase()));
      const toCreate = PIPELINE_STARTER_CATALOG.filter(
        (item) => !existingNames.has(item.name.toLowerCase())
      );
      for (const item of toCreate) {
        await fetch("/api/products", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(item),
        });
      }
      await fetchInventory();
    } catch (err) {
      console.error(err);
    } finally {
      setIsSeeding(false);
    }
  };

  const selectedProduct = products.find((p) => p.id === selectedProductId);
  const lowStockCount = products.filter((p) => Number(p.stockQty) < Number(p.minStock)).length;

  const filteredProducts = products.filter((p) => {
    if (categoryFilter !== "All" && (p.category || "") !== categoryFilter) return false;
    if (search.trim()) {
      const q = search.toLowerCase();
      return (
        p.name.toLowerCase().includes(q) ||
        (p.category || "").toLowerCase().includes(q) ||
        (p.hsnCode || "").toLowerCase().includes(q)
      );
    }
    return true;
  });

  const filteredAllocations = allocations.filter((a) => {
    if (siteFilter && a.siteId !== siteFilter) return false;
    if (search.trim()) {
      const q = search.toLowerCase();
      return (
        (a.product?.name || "").toLowerCase().includes(q) ||
        (a.site?.name || "").toLowerCase().includes(q) ||
        (a.reason || "").toLowerCase().includes(q)
      );
    }
    return true;
  });

  // Compute total allocated qty per product
  const allocatedByProduct: Record<string, number> = {};
  for (const a of allocations) {
    if (a.approvalStatus === "APPROVED") {
      allocatedByProduct[a.productId] = (allocatedByProduct[a.productId] || 0) + Number(a.qty);
    }
  }

  return (
    <Navigation>
      <div className="space-y-6">
        {/* Header */}
        <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4 pb-5 border-b border-border/80">
          <div>
            <h1 className="text-xl sm:text-2xl font-semibold text-foreground tracking-tight">
              Equipment & Stock Inventory
            </h1>
            <p className="text-sm text-muted-foreground mt-1">
              Track welding machines, cutters, gas cylinders, consumables & site-wise allocations
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <Button
              variant="outline"
              size="sm"
              onClick={handleLoadPipelineCatalog}
              isLoading={isSeeding}
              className="cursor-pointer"
            >
              <Sparkles size={15} /> Load Pipeline Catalog
            </Button>
            <Button
              variant="outline"
              size="sm"
              onClick={() => setIsAddModalOpen(true)}
              className="cursor-pointer"
            >
              <Plus size={15} /> Add Machine / Item
            </Button>
            {products.length > 0 && sites.length > 0 && (
              <Button
                size="sm"
                onClick={() => {
                  setAllocForm({
                    siteId: sites[0]?.id || "",
                    productId: products[0]?.id || "",
                    qty: 1,
                    reason: "",
                  });
                  setIsAllocateModalOpen(true);
                }}
                className="cursor-pointer"
              >
                <Send size={15} /> Allocate to Site
              </Button>
            )}
            {products.length > 0 && (
              <Button
                variant="secondary"
                size="sm"
                onClick={() => {
                  setSelectedProductId(selectedProductId || products[0]?.id || "");
                  setIsModalOpen(true);
                }}
                className="cursor-pointer"
              >
                <RefreshCw size={15} /> Adjust Stock
              </Button>
            )}
          </div>
        </div>

        {/* Summary KPIs */}
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
          <Card className="p-4">
            <p className="text-xs font-medium text-muted-foreground">Total Equipment & Items</p>
            <p className="text-2xl font-semibold text-foreground mt-1 tabular-nums">{products.length}</p>
          </Card>
          <Card className="p-4">
            <p className="text-xs font-medium text-muted-foreground">Units in Godown / Store</p>
            <p className="text-2xl font-semibold text-emerald-600 dark:text-emerald-400 mt-1 tabular-nums">
              {formatNumber(products.reduce((s, p) => s + Number(p.stockQty), 0))}
            </p>
          </Card>
          <Card className="p-4">
            <p className="text-xs font-medium text-muted-foreground">Allocated to Sites</p>
            <p className="text-2xl font-semibold text-primary dark:text-blue-400 mt-1 tabular-nums">
              {formatNumber(
                allocations
                  .filter((a) => a.approvalStatus === "APPROVED")
                  .reduce((s, a) => s + Number(a.qty), 0)
              )}
            </p>
          </Card>
          <Card className="p-4">
            <p className="text-xs font-medium text-muted-foreground">Low Stock Alerts</p>
            <p className="text-2xl font-semibold text-rose-600 dark:text-rose-400 mt-1 tabular-nums">
              {lowStockCount}
            </p>
          </Card>
        </div>

        {/* Alerts Banner */}
        {lowStockCount > 0 && (
          <div className="rounded-xl border border-rose-500/30 bg-rose-500/5 p-4 flex items-center gap-3">
            <AlertTriangle className="text-rose-500 shrink-0" size={20} />
            <div>
              <p className="font-semibold text-sm text-foreground">Low Stock Warning</p>
              <p className="text-xs text-muted-foreground">
                {lowStockCount} equipment/consumable item(s) are below minimum threshold.
              </p>
            </div>
          </div>
        )}

        {/* Tab Toggle & Filters */}
        <div className="flex flex-col md:flex-row md:items-center justify-between gap-3">
          <div className="flex gap-1 p-1 rounded-xl bg-muted border border-border w-full md:w-auto">
            <button
              onClick={() => setActiveTab("stock")}
              className={`px-4 py-2 text-xs sm:text-sm font-medium rounded-lg transition-colors cursor-pointer flex items-center gap-1.5 ${
                activeTab === "stock"
                  ? "bg-card text-foreground shadow-2xs font-semibold"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              <Wrench size={15} /> Store Stock Ledger
            </button>
            <button
              onClick={() => setActiveTab("allocations")}
              className={`px-4 py-2 text-xs sm:text-sm font-medium rounded-lg transition-colors cursor-pointer flex items-center gap-1.5 ${
                activeTab === "allocations"
                  ? "bg-card text-foreground shadow-2xs font-semibold"
                  : "text-muted-foreground hover:text-foreground"
              }`}
            >
              <MapPin size={15} /> Site-Wise Allocations ({allocations.length})
            </button>
          </div>

          <div className="relative w-full md:w-72">
            <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground" size={15} />
            <input
              type="text"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search machine, rod, cylinder, site..."
              className="h-9 w-full pl-9 pr-3 rounded-lg border border-input bg-card text-xs sm:text-sm text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/25"
            />
          </div>
        </div>

        {/* Category Filter Pills (for Stock tab) */}
        {activeTab === "stock" && (
          <div className="flex flex-wrap gap-1.5">
            {CATEGORIES.map((cat) => (
              <button
                key={cat}
                onClick={() => setCategoryFilter(cat)}
                className={`px-3 py-1.5 rounded-lg text-xs font-medium border transition-colors cursor-pointer ${
                  categoryFilter === cat
                    ? "bg-primary text-white border-primary"
                    : "bg-card text-muted-foreground border-border hover:text-foreground"
                }`}
              >
                {cat}
              </button>
            ))}
          </div>
        )}

        {isLoading ? (
          <div className="flex items-center justify-center py-20">
            <Loader2 size={32} className="animate-spin text-muted-foreground" />
          </div>
        ) : activeTab === "stock" ? (
          <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
            {/* Products Inventory List */}
            <div className="lg:col-span-2">
              <Card>
                <CardHeader>
                  <CardTitle className="text-base flex items-center gap-2">
                    <Package size={17} className="text-amber-600 dark:text-amber-400" /> Equipment & Materials Ledger
                  </CardTitle>
                </CardHeader>
                <CardContent className="p-0">
                  <div className="overflow-x-auto">
                    <table className="w-full text-left text-sm">
                      <thead>
                        <tr className="border-b border-border bg-muted/50">
                          <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground">Machine / Item</th>
                          <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground text-right">In Store</th>
                          <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground text-right">On Sites</th>
                          <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground text-center">Status</th>
                          <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground text-right">Action</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-border/60">
                        {filteredProducts.length === 0 ? (
                          <tr>
                            <td colSpan={5} className="px-4 py-10 text-center text-sm text-muted-foreground">
                              No items match this filter. Click <strong>Load Pipeline Catalog</strong> or <strong>Add Machine / Item</strong>.
                            </td>
                          </tr>
                        ) : (
                          filteredProducts.map((p) => {
                            const qty = Number(p.stockQty);
                            const min = Number(p.minStock);
                            const onSite = allocatedByProduct[p.id] || 0;
                            const isLow = qty < min;
                            const isSelected = selectedProductId === p.id;

                            return (
                              <tr
                                key={p.id}
                                onClick={() => {
                                  setSelectedProductId(p.id);
                                  loadMovements(p.id);
                                }}
                                className={`cursor-pointer transition-colors ${
                                  isSelected ? "bg-primary/5 dark:bg-blue-500/10" : "hover:bg-muted/30"
                                }`}
                              >
                                <td className="px-4 py-3">
                                  <p className="font-medium text-foreground">{p.name}</p>
                                  <div className="flex items-center gap-2 mt-0.5">
                                    {p.category && (
                                      <span className="text-[11px] text-muted-foreground">{p.category}</span>
                                    )}
                                    {p.hsnCode && (
                                      <span className="text-[11px] font-mono text-muted-foreground">HSN {p.hsnCode}</span>
                                    )}
                                  </div>
                                </td>
                                <td className="px-4 py-3 text-right font-semibold text-foreground tabular-nums">
                                  {formatNumber(qty)} <span className="text-xs font-normal text-muted-foreground">{p.unit}</span>
                                </td>
                                <td className="px-4 py-3 text-right font-medium text-primary dark:text-blue-400 tabular-nums">
                                  {formatNumber(onSite)} <span className="text-xs font-normal text-muted-foreground">{p.unit}</span>
                                </td>
                                <td className="px-4 py-3 text-center">
                                  {isLow ? (
                                    <Badge variant="danger">Low Stock</Badge>
                                  ) : (
                                    <Badge variant="success">Available</Badge>
                                  )}
                                </td>
                                <td className="px-4 py-3 text-right">
                                  <Button
                                    variant="ghost"
                                    size="sm"
                                    onClick={(e) => {
                                      e.stopPropagation();
                                      setAllocForm({
                                        siteId: sites[0]?.id || "",
                                        productId: p.id,
                                        qty: 1,
                                        reason: "",
                                      });
                                      setIsAllocateModalOpen(true);
                                    }}
                                  >
                                    <Send size={13} /> Issue
                                  </Button>
                                </td>
                              </tr>
                            );
                          })
                        )}
                      </tbody>
                    </table>
                  </div>
                </CardContent>
              </Card>
            </div>

            {/* Movement Audit Log */}
            <div>
              <Card className="h-full">
                <CardHeader>
                  <CardTitle className="text-base flex items-center gap-2">
                    <History size={17} className="text-amber-600 dark:text-amber-400" /> Stock History
                  </CardTitle>
                  <p className="text-xs text-muted-foreground">
                    {selectedProduct ? selectedProduct.name : "Select an item to view IN/OUT history"}
                  </p>
                </CardHeader>
                <CardContent>
                  {!selectedProductId ? (
                    <div className="text-center py-12 text-muted-foreground text-xs">
                      Click any machine or material row to view stock movements.
                    </div>
                  ) : isMovementsLoading ? (
                    <div className="flex items-center justify-center py-12">
                      <Loader2 size={24} className="animate-spin text-muted-foreground" />
                    </div>
                  ) : movements.length === 0 ? (
                    <div className="text-center py-12 text-muted-foreground text-xs">
                      No movement history logged yet.
                    </div>
                  ) : (
                    <div className="space-y-3 max-h-[420px] overflow-y-auto pr-1 custom-scrollbar">
                      {movements.map((m) => (
                        <div key={m.id} className="flex items-start justify-between p-3 rounded-lg bg-muted/40 border border-border/60 text-xs">
                          <div className="flex items-start gap-2.5">
                            <div className={`p-1.5 rounded-full ${m.type === "IN" || m.type === "OPENING" ? "bg-emerald-500/10 text-emerald-600" : "bg-rose-500/10 text-rose-600"}`}>
                              {m.type === "IN" || m.type === "OPENING" ? <ArrowUp size={13} /> : <ArrowDown size={13} />}
                            </div>
                            <div>
                              <p className="font-semibold text-foreground">{m.type}</p>
                              <p className="text-muted-foreground text-[11px]">{m.reason || "Stock update"}</p>
                              <p className="text-[10px] text-muted-foreground/70 mt-0.5">
                                {new Date(m.createdAt).toLocaleString("en-IN")}
                              </p>
                            </div>
                          </div>
                          <span className={`font-semibold tabular-nums ${m.type === "OUT" ? "text-rose-600" : "text-emerald-600"}`}>
                            {m.type === "OUT" ? "-" : "+"}{formatNumber(Number(m.qty))}
                          </span>
                        </div>
                      ))}
                    </div>
                  )}
                </CardContent>
              </Card>
            </div>
          </div>
        ) : (
          /* Site-Wise Allocations Ledger */
          <Card>
            <CardHeader className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
              <div>
                <CardTitle className="text-base flex items-center gap-2">
                  <MapPin size={17} className="text-amber-600 dark:text-amber-400" /> Site-Wise Equipment & Material Allocations
                </CardTitle>
                <p className="text-xs text-muted-foreground mt-0.5">
                  Record of which welding machines, cutters, cylinders & materials are allotted to which site
                </p>
              </div>
              <select
                value={siteFilter}
                onChange={(e) => setSiteFilter(e.target.value)}
                className="h-9 rounded-lg border border-input bg-card px-3 text-xs font-medium text-foreground"
              >
                <option value="">All Sites</option>
                {sites.map((s) => (
                  <option key={s.id} value={s.id}>
                    {s.name}
                  </option>
                ))}
              </select>
            </CardHeader>
            <CardContent className="p-0">
              <div className="overflow-x-auto">
                <table className="w-full text-left text-sm">
                  <thead>
                    <tr className="border-b border-border bg-muted/50">
                      <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground">Site</th>
                      <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground">Equipment / Material</th>
                      <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground text-right">Qty</th>
                      <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground">Notes / Issued By</th>
                      <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground text-center">Status</th>
                      <th className="px-4 py-2.5 text-xs font-semibold text-muted-foreground text-right">Date</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-border/60">
                    {filteredAllocations.length === 0 ? (
                      <tr>
                        <td colSpan={6} className="px-4 py-12 text-center text-sm text-muted-foreground">
                          No site allocations recorded yet. Click <strong>Allocate to Site</strong> to assign machines or consumables.
                        </td>
                      </tr>
                    ) : (
                      filteredAllocations.map((a) => (
                        <tr key={a.id} className="hover:bg-muted/30">
                          <td className="px-4 py-3">
                            <p className="font-medium text-foreground">{a.site?.name || "Site"}</p>
                            {a.site?.location && (
                              <p className="text-xs text-muted-foreground">{a.site.location}</p>
                            )}
                          </td>
                          <td className="px-4 py-3">
                            <p className="font-medium text-foreground">{a.product?.name || "Item"}</p>
                            {a.product?.category && (
                              <p className="text-xs text-muted-foreground">{a.product.category}</p>
                            )}
                          </td>
                          <td className="px-4 py-3 text-right font-semibold tabular-nums">
                            {formatNumber(Number(a.qty))} {a.product?.unit || ""}
                          </td>
                          <td className="px-4 py-3 text-xs text-muted-foreground">
                            {a.reason || "—"} • By {a.createdByName}
                          </td>
                          <td className="px-4 py-3 text-center">
                            <Badge
                              variant={
                                a.approvalStatus === "APPROVED"
                                  ? "success"
                                  : a.approvalStatus === "REJECTED"
                                  ? "danger"
                                  : "warning"
                              }
                            >
                              {a.approvalStatus}
                            </Badge>
                          </td>
                          <td className="px-4 py-3 text-right text-xs text-muted-foreground tabular-nums">
                            {new Date(a.createdAt).toLocaleDateString("en-IN")}
                          </td>
                        </tr>
                      ))
                    )}
                  </tbody>
                </table>
              </div>
            </CardContent>
          </Card>
        )}

        {/* Adjust Stock Modal */}
        {isModalOpen && (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 backdrop-blur-xs p-4">
            <Card className="w-full max-w-md border-border shadow-xl">
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-base">Adjust Store Stock</CardTitle>
                <button onClick={() => setIsModalOpen(false)} className="text-muted-foreground hover:text-foreground cursor-pointer">
                  <X size={18} />
                </button>
              </CardHeader>
              <CardContent>
                <form onSubmit={handleAdjustStock} className="space-y-4">
                  <div className="space-y-1.5">
                    <label className="text-xs font-medium text-foreground">Equipment / Item</label>
                    <select
                      value={selectedProductId}
                      onChange={(e) => setSelectedProductId(e.target.value)}
                      className="h-10 w-full rounded-lg border border-input bg-card px-3 text-sm text-foreground"
                    >
                      {products.map((p) => (
                        <option key={p.id} value={p.id}>
                          {p.name} (In Store: {formatNumber(Number(p.stockQty))} {p.unit})
                        </option>
                      ))}
                    </select>
                  </div>
                  <div className="space-y-1.5">
                    <label className="text-xs font-medium text-foreground">Movement Type</label>
                    <select
                      value={adjustType}
                      onChange={(e) => setAdjustType(e.target.value as any)}
                      className="h-10 w-full rounded-lg border border-input bg-card px-3 text-sm text-foreground"
                    >
                      <option value="IN">Stock IN (Purchased / Returned from Site)</option>
                      <option value="OUT">Stock OUT (Damaged / Consumed)</option>
                      <option value="ADJUSTMENT">Audit Adjustment</option>
                    </select>
                  </div>
                  <Input
                    label="Quantity"
                    type="number"
                    min="0.01"
                    step="0.01"
                    value={adjustQty || ""}
                    onChange={(e) => setAdjustQty(parseFloat(e.target.value) || 0)}
                    required
                  />
                  <Input
                    label="Reason / Remarks"
                    placeholder="e.g. Returned from Pilibhit site"
                    value={adjustReason}
                    onChange={(e) => setAdjustReason(e.target.value)}
                  />
                  <div className="flex justify-end gap-2 pt-2">
                    <Button type="button" variant="outline" onClick={() => setIsModalOpen(false)}>
                      Cancel
                    </Button>
                    <Button type="submit" isLoading={isSubmitting}>
                      Update Stock
                    </Button>
                  </div>
                </form>
              </CardContent>
            </Card>
          </div>
        )}

        {/* Add New Machine / Item Modal */}
        {isAddModalOpen && (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 backdrop-blur-xs p-4">
            <Card className="w-full max-w-lg border-border shadow-xl">
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-base">Add Machine / Pipeline Material</CardTitle>
                <button onClick={() => setIsAddModalOpen(false)} className="text-muted-foreground hover:text-foreground cursor-pointer">
                  <X size={18} />
                </button>
              </CardHeader>
              <CardContent>
                <form onSubmit={handleAddProduct} className="space-y-3.5">
                  <Input
                    label="Machine / Item Name *"
                    placeholder="e.g. Arc Welding Machine 400A"
                    value={newItem.name}
                    onChange={(e) => setNewItem({ ...newItem, name: e.target.value })}
                    required
                  />
                  <div className="grid grid-cols-2 gap-3">
                    <div className="space-y-1.5">
                      <label className="text-xs font-medium text-foreground">Category</label>
                      <select
                        value={newItem.category}
                        onChange={(e) => setNewItem({ ...newItem, category: e.target.value })}
                        className="h-10 w-full rounded-lg border border-input bg-card px-3 text-sm text-foreground"
                      >
                        {CATEGORIES.filter((c) => c !== "All").map((c) => (
                          <option key={c} value={c}>{c}</option>
                        ))}
                      </select>
                    </div>
                    <Input
                      label="Unit *"
                      placeholder="Nos / Box / Set / Kg"
                      value={newItem.unit}
                      onChange={(e) => setNewItem({ ...newItem, unit: e.target.value })}
                      required
                    />
                  </div>
                  <div className="grid grid-cols-3 gap-3">
                    <Input
                      label="Opening Stock"
                      type="number"
                      min="0"
                      value={newItem.stockQty}
                      onChange={(e) => setNewItem({ ...newItem, stockQty: parseFloat(e.target.value) || 0 })}
                    />
                    <Input
                      label="Min Threshold"
                      type="number"
                      min="0"
                      value={newItem.minStock}
                      onChange={(e) => setNewItem({ ...newItem, minStock: parseFloat(e.target.value) || 0 })}
                    />
                    <Input
                      label="Approx Rate (₹)"
                      type="number"
                      min="0"
                      value={newItem.price}
                      onChange={(e) => setNewItem({ ...newItem, price: parseFloat(e.target.value) || 0 })}
                    />
                  </div>
                  <div className="flex justify-end gap-2 pt-2">
                    <Button type="button" variant="outline" onClick={() => setIsAddModalOpen(false)}>
                      Cancel
                    </Button>
                    <Button type="submit" isLoading={isSubmitting}>
                      Save to Inventory
                    </Button>
                  </div>
                </form>
              </CardContent>
            </Card>
          </div>
        )}

        {/* Allocate Equipment / Material to Site Modal */}
        {isAllocateModalOpen && (
          <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 backdrop-blur-xs p-4">
            <Card className="w-full max-w-md border-border shadow-xl">
              <CardHeader className="flex flex-row items-center justify-between pb-2">
                <CardTitle className="text-base">Allocate Equipment / Material to Site</CardTitle>
                <button onClick={() => setIsAllocateModalOpen(false)} className="text-muted-foreground hover:text-foreground cursor-pointer">
                  <X size={18} />
                </button>
              </CardHeader>
              <CardContent>
                <form onSubmit={handleAllocateToSite} className="space-y-4">
                  <div className="space-y-1.5">
                    <label className="text-xs font-medium text-foreground">Target Site *</label>
                    <select
                      value={allocForm.siteId}
                      onChange={(e) => setAllocForm({ ...allocForm, siteId: e.target.value })}
                      className="h-10 w-full rounded-lg border border-input bg-card px-3 text-sm text-foreground"
                      required
                    >
                      {sites.map((s) => (
                        <option key={s.id} value={s.id}>
                          {s.name} {s.location ? `(${s.location})` : ""}
                        </option>
                      ))}
                    </select>
                  </div>
                  <div className="space-y-1.5">
                    <label className="text-xs font-medium text-foreground">Machine / Material *</label>
                    <select
                      value={allocForm.productId}
                      onChange={(e) => setAllocForm({ ...allocForm, productId: e.target.value })}
                      className="h-10 w-full rounded-lg border border-input bg-card px-3 text-sm text-foreground"
                      required
                    >
                      {products.map((p) => (
                        <option key={p.id} value={p.id}>
                          {p.name} (In Store: {formatNumber(Number(p.stockQty))} {p.unit})
                        </option>
                      ))}
                    </select>
                  </div>
                  <Input
                    label="Quantity to Allocate *"
                    type="number"
                    min="0.01"
                    step="0.01"
                    value={allocForm.qty}
                    onChange={(e) => setAllocForm({ ...allocForm, qty: parseFloat(e.target.value) || 1 })}
                    required
                  />
                  <Input
                    label="Purpose / Handover Note"
                    placeholder="e.g. Sent with Supervisor Ramesh"
                    value={allocForm.reason}
                    onChange={(e) => setAllocForm({ ...allocForm, reason: e.target.value })}
                  />
                  <div className="flex justify-end gap-2 pt-2">
                    <Button type="button" variant="outline" onClick={() => setIsAllocateModalOpen(false)}>
                      Cancel
                    </Button>
                    <Button type="submit" isLoading={isSubmitting}>
                      Allocate to Site
                    </Button>
                  </div>
                </form>
              </CardContent>
            </Card>
          </div>
        )}
      </div>
    </Navigation>
  );
}
