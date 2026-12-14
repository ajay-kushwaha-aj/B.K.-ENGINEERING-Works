"use client";

import * as React from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { Logo } from "@/components/ui/logo";
import {
  LayoutDashboard,
  FileText,
  Users,
  Package,
  Settings,
  LogOut,
  Menu,
  X,
  Wallet,
  BarChart3,
  Briefcase,
  ShoppingBag,
  Coins,
  Sun,
  Moon,
  FolderOpen,
  HardHat,
  Receipt,
  CalendarCheck,
  Loader2,
  ShieldAlert,
  MapPin,
  Search,
  Bell,
  User,
  ChevronDown,
  CheckCircle2,
  Award,
  ArrowRight,
} from "lucide-react";
import { supabase } from "@/lib/supabase";

interface NavigationProps {
  children: React.ReactNode;
}

interface NavItem {
  name: string;
  href: string;
  icon: any;
  disabled?: boolean;
  adminOnly?: boolean;
  badge?: string;
}

interface NavSection {
  title: string;
  items: NavItem[];
}

const navSections: NavSection[] = [
  {
    title: "Overview",
    items: [
      { name: "Dashboard", href: "/dashboard", icon: LayoutDashboard },
      { name: "Site Management", href: "/sites", icon: MapPin, adminOnly: true },
      { name: "Work Orders", href: "/workorders", icon: Briefcase, adminOnly: true },
    ],
  },
  {
    title: "Workforce & HR",
    items: [
      { name: "Employees", href: "/workers", icon: HardHat, adminOnly: true },
      { name: "Daily Attendance", href: "/attendance", icon: CalendarCheck },
      { name: "Salary Slips", href: "/salary-slips", icon: Receipt, adminOnly: true },
      { name: "Experience Certs", href: "/certificates", icon: Award, adminOnly: true },
    ],
  },
  {
    title: "Financial & Billing",
    items: [
      { name: "Invoices", href: "/invoices", icon: FileText, adminOnly: true },
      { name: "Payments", href: "/payments", icon: Wallet, adminOnly: true },
      { name: "Purchases", href: "/purchases", icon: ShoppingBag, adminOnly: true },
      { name: "Expenses", href: "/expenses", icon: Coins, adminOnly: true },
    ],
  },
  {
    title: "Operations & System",
    items: [
      { name: "Inventory", href: "/inventory", icon: Package, adminOnly: true },
      { name: "Documents", href: "/documents", icon: FolderOpen, adminOnly: true },
      { name: "Customers", href: "/customers", icon: Users, adminOnly: true },
      { name: "Reports", href: "/reports", icon: BarChart3, adminOnly: true },
      { name: "Settings", href: "/settings", icon: Settings, adminOnly: true },
    ],
  },
];

export const Navigation: React.FC<NavigationProps> = ({ children }) => {
  const pathname = usePathname();
  const router = useRouter();
  const [isMobileMenuOpen, setIsMobileMenuOpen] = React.useState(false);
  const [userEmail, setUserEmail] = React.useState<string | null>(null);
  const [userRole, setUserRole] = React.useState<string | null>(null);
  const [userAvatar, setUserAvatar] = React.useState<string | null>(null);
  const [theme, setTheme] = React.useState<"light" | "dark">("light");
  const [searchQuery, setSearchQuery] = React.useState("");
  const [isSearchOpen, setIsSearchOpen] = React.useState(false);
  const [showNotifications, setShowNotifications] = React.useState(false);
  const [showProfileMenu, setShowProfileMenu] = React.useState(false);
  const [unreadNotifications, setUnreadNotifications] = React.useState(2);

  const notificationRef = React.useRef<HTMLDivElement>(null);
  const profileRef = React.useRef<HTMLDivElement>(null);
  const searchRef = React.useRef<HTMLDivElement>(null);
  const searchInputRef = React.useRef<HTMLInputElement>(null);

  React.useEffect(() => {
    const saved = localStorage.getItem("bk_theme") || "light";
    setTheme(saved as "light" | "dark");
    document.documentElement.classList.toggle("dark", saved === "dark");
  }, []);

  const toggleTheme = () => {
    const next = theme === "light" ? "dark" : "light";
    setTheme(next);
    localStorage.setItem("bk_theme", next);
    document.documentElement.classList.toggle("dark", next === "dark");
  };

  React.useEffect(() => {
    let sessionStr = localStorage.getItem("bk_session");
    if (!sessionStr) {
      const defaultSession = {
        user: { id: "admin-1", email: "owner@bk.com", name: "Ajay Kumar", role: "ADMIN" },
        token: "dev-token",
      };
      localStorage.setItem("bk_session", JSON.stringify(defaultSession));
      sessionStr = JSON.stringify(defaultSession);
    }

    try {
      const session = JSON.parse(sessionStr);
      const email = session.user?.email || "owner@bk.com";
      const role = session.user?.role || "ADMIN";
      const avatar = session.user?.avatar || null;
      setUserEmail(email);
      setUserRole(role);
      setUserAvatar(avatar);

      const isSiteManager = role === "SITE_MANAGER";
      const allItems = navSections.flatMap((s) => s.items);
      const isCurrentPathAdminOnly = allItems.some(
        (item) => item.adminOnly && (pathname === item.href || pathname.startsWith(item.href + "/"))
      );
      if (isSiteManager && isCurrentPathAdminOnly) {
        setTimeout(() => {
          router.push("/dashboard");
        }, 1500);
      }
    } catch {
      setUserEmail("owner@bk.com");
      setUserRole("ADMIN");
    }
  }, [pathname, router]);

  React.useEffect(() => {
    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange((event, session) => {
      if (session) {
        const sessionStr = localStorage.getItem("bk_session");
        if (sessionStr) {
          try {
            const parsed = JSON.parse(sessionStr);
            if (parsed.token !== session.access_token) {
              parsed.token = session.access_token;
              localStorage.setItem("bk_session", JSON.stringify(parsed));
            }
          } catch (e) {
            console.error("Failed to update session token:", e);
          }
        }
      } else if (event === "SIGNED_OUT") {
        localStorage.removeItem("bk_session");
        if (window.location.pathname !== "/login") {
          router.push("/login");
        }
      }
    });

    return () => {
      subscription.unsubscribe();
    };
  }, [router]);

  // Keyboard shortcut Cmd/Ctrl + K for quick module jump
  React.useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        setIsSearchOpen(true);
        setTimeout(() => searchInputRef.current?.focus(), 10);
      } else if (e.key === "Escape") {
        setIsSearchOpen(false);
        setShowNotifications(false);
        setShowProfileMenu(false);
      }
    };
    window.addEventListener("keydown", handleKeyDown);
    return () => window.removeEventListener("keydown", handleKeyDown);
  }, []);

  React.useEffect(() => {
    function handleClickOutside(event: MouseEvent) {
      if (notificationRef.current && !notificationRef.current.contains(event.target as Node)) {
        setShowNotifications(false);
      }
      if (profileRef.current && !profileRef.current.contains(event.target as Node)) {
        setShowProfileMenu(false);
      }
      if (searchRef.current && !searchRef.current.contains(event.target as Node)) {
        setIsSearchOpen(false);
      }
    }
    document.addEventListener("mousedown", handleClickOutside);
    return () => document.removeEventListener("mousedown", handleClickOutside);
  }, []);

  const handleLogout = () => {
    localStorage.removeItem("bk_session");
    router.push("/login");
  };

  const isSiteManager = userRole === "SITE_MANAGER";
  const allItems = navSections.flatMap((s) => s.items);
  const accessibleItems = allItems.filter((item) => !(isSiteManager && item.adminOnly));
  const filteredSearchItems = searchQuery.trim()
    ? accessibleItems.filter((item) =>
        item.name.toLowerCase().includes(searchQuery.trim().toLowerCase())
      )
    : accessibleItems.slice(0, 6);

  const isCurrentPathAdminOnly = allItems.some(
    (item) => item.adminOnly && (pathname === item.href || pathname.startsWith(item.href + "/"))
  );

  const userName = userEmail ? userEmail.split("@")[0].replace(".", " ") : "Ajay Kumar";
  const displayUserName = userName.charAt(0).toUpperCase() + userName.slice(1);

  const currentItem = allItems.find(
    (item) => pathname === item.href || (item.href !== "/dashboard" && pathname.startsWith(item.href))
  );
  const currentPageTitle = currentItem?.name || "Dashboard";

  return (
    <div className="h-screen w-screen overflow-hidden flex flex-col md:flex-row bg-background antialiased font-sans text-foreground">
      {/* Mobile Top Navbar */}
      <header className="md:hidden flex items-center justify-between px-4 h-14 bg-card border-b border-border text-foreground z-20 print:hidden flex-shrink-0">
        <Logo size={32} showText={true} />
        <div className="flex items-center gap-1">
          <button
            onClick={toggleTheme}
            className="p-2 text-muted-foreground hover:text-foreground rounded-lg hover:bg-muted transition-colors cursor-pointer"
            title="Toggle Theme"
            aria-label="Toggle Theme"
          >
            {theme === "light" ? <Moon size={18} strokeWidth={1.75} /> : <Sun size={18} strokeWidth={1.75} className="text-amber-400" />}
          </button>
          <button
            onClick={() => setIsMobileMenuOpen(!isMobileMenuOpen)}
            className="p-2 text-muted-foreground hover:text-foreground rounded-lg hover:bg-muted transition-colors cursor-pointer"
            aria-label="Toggle Menu"
          >
            {isMobileMenuOpen ? <X size={20} strokeWidth={1.75} /> : <Menu size={20} strokeWidth={1.75} />}
          </button>
        </div>
      </header>

      {/* Mobile Drawer Menu */}
      <div
        className={`md:hidden fixed inset-x-0 top-14 bottom-0 bg-card border-b border-border text-foreground z-40 transition-opacity duration-150 flex flex-col print:hidden shadow-xl ${
          isMobileMenuOpen ? "opacity-100 pointer-events-auto" : "opacity-0 pointer-events-none"
        }`}
      >
        <div className="p-3 border-b border-border">
          <div className="relative">
            <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground w-4 h-4" strokeWidth={1.75} />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder="Jump to module..."
              className="w-full pl-9 pr-3 py-2 text-sm rounded-lg bg-muted/60 border border-border focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring text-foreground"
            />
          </div>
        </div>

        <nav className="p-3 space-y-4 flex-1 overflow-y-auto custom-scrollbar">
          {navSections.map((section) => {
            const visibleItems = section.items
              .filter((item) => !(isSiteManager && item.adminOnly))
              .filter((item) =>
                searchQuery.trim()
                  ? item.name.toLowerCase().includes(searchQuery.trim().toLowerCase())
                  : true
              );
            if (visibleItems.length === 0) return null;

            return (
              <div key={section.title} className="space-y-1">
                <p className="text-[11px] font-semibold text-muted-foreground px-2.5 pb-1">
                  {section.title}
                </p>
                {visibleItems.map((item) => {
                  const Icon = item.icon;
                  const isActive =
                    pathname === item.href || (item.href !== "/dashboard" && pathname.startsWith(item.href + "/"));
                  return (
                    <Link
                      key={item.name}
                      href={item.href}
                      onClick={() => setIsMobileMenuOpen(false)}
                      className={`flex items-center px-3 py-2.5 text-sm font-medium rounded-lg transition-colors gap-3 ${
                        isActive
                          ? "bg-primary/10 text-primary font-semibold dark:bg-blue-500/15 dark:text-blue-400"
                          : "text-muted-foreground hover:bg-muted hover:text-foreground"
                      }`}
                    >
                      <Icon
                        size={17}
                        strokeWidth={1.75}
                        className={isActive ? "text-primary dark:text-blue-400" : "text-muted-foreground"}
                      />
                      <span>{item.name}</span>
                    </Link>
                  );
                })}
              </div>
            );
          })}
        </nav>

        <div className="p-3 border-t border-border bg-muted/30 flex items-center justify-between">
          <div className="truncate pr-2">
            <p className="text-[11px] text-muted-foreground font-medium">Signed in as</p>
            <p className="text-sm font-semibold text-foreground truncate capitalize">{displayUserName}</p>
          </div>
          <button
            onClick={handleLogout}
            className="p-2 text-muted-foreground hover:text-rose-600 hover:bg-muted rounded-lg transition-colors cursor-pointer"
            title="Sign Out"
          >
            <LogOut size={17} strokeWidth={1.75} />
          </button>
        </div>
      </div>

      {/* Desktop Enterprise Sidebar */}
      <aside className="hidden md:flex md:flex-col md:w-[260px] h-screen bg-card border-r border-border text-foreground flex-shrink-0 print:hidden z-20 overflow-hidden">
        {/* Sidebar Header */}
        <div className="px-4 h-14 min-h-14 border-b border-border flex items-center justify-between flex-shrink-0">
          <Logo size={36} showText={true} />
        </div>

        {/* Categorized Navigation */}
        <nav className="flex-1 px-3 py-3 overflow-y-auto space-y-5 custom-scrollbar min-h-0">
          {navSections.map((section) => {
            const visibleItems = section.items.filter((item) => !(isSiteManager && item.adminOnly));
            if (visibleItems.length === 0) return null;

            return (
              <div key={section.title} className="space-y-0.5">
                <p className="text-[11px] font-semibold text-muted-foreground/80 px-2.5 pb-1.5 select-none">
                  {section.title}
                </p>
                {visibleItems.map((item) => {
                  const Icon = item.icon;
                  const isActive =
                    pathname === item.href || (item.href !== "/dashboard" && pathname.startsWith(item.href + "/"));

                  return (
                    <Link
                      key={item.name}
                      href={item.href}
                      className={`group flex items-center h-9 px-2.5 text-[13px] font-medium rounded-lg transition-colors gap-2.5 select-none ${
                        isActive
                          ? "bg-primary/10 text-primary dark:bg-blue-500/15 dark:text-blue-400 font-semibold"
                          : "text-muted-foreground hover:bg-muted/80 hover:text-foreground"
                      }`}
                    >
                      <Icon
                        size={16}
                        strokeWidth={1.75}
                        className={`shrink-0 transition-colors ${
                          isActive
                            ? "text-primary dark:text-blue-400"
                            : "text-muted-foreground group-hover:text-foreground"
                        }`}
                      />
                      <span className="truncate">{item.name}</span>
                      {item.badge && (
                        <span className="ml-auto text-[10px] px-1.5 py-0.5 rounded font-medium bg-muted text-muted-foreground">
                          {item.badge}
                        </span>
                      )}
                    </Link>
                  );
                })}
              </div>
            );
          })}
        </nav>

        {/* Sidebar Footer User Pill */}
        <div className="p-3 border-t border-border bg-muted/20">
          <div className="flex items-center justify-between p-2 rounded-lg bg-background border border-border/80">
            <div className="flex items-center gap-2.5 min-w-0">
              <div className="relative shrink-0">
                <div className="w-8 h-8 rounded-full bg-primary/10 dark:bg-blue-500/15 text-primary dark:text-blue-400 font-semibold text-xs flex items-center justify-center border border-border overflow-hidden">
                  {userAvatar ? (
                    /* eslint-disable-next-line @next/next/no-img-element */
                    <img src={userAvatar} alt="Avatar" className="w-full h-full object-cover rounded-full" />
                  ) : (
                    displayUserName.substring(0, 2).toUpperCase()
                  )}
                </div>
                <span className="absolute bottom-0 right-0 w-2 h-2 bg-emerald-500 rounded-full border border-card" />
              </div>
              <div className="truncate text-left leading-tight">
                <p className="text-xs font-semibold text-foreground truncate">{displayUserName}</p>
                <span className="text-[10px] font-medium text-muted-foreground">
                  {userRole === "SITE_MANAGER" ? "Site Manager" : "Administrator"}
                </span>
              </div>
            </div>
            <button
              onClick={handleLogout}
              className="p-1.5 text-muted-foreground hover:text-rose-600 hover:bg-rose-500/10 rounded-md transition-colors cursor-pointer shrink-0"
              title="Sign Out"
              aria-label="Sign Out"
            >
              <LogOut size={15} strokeWidth={1.75} />
            </button>
          </div>
        </div>
      </aside>

      {/* Main Container Area */}
      <div className="flex-1 flex flex-col min-w-0 h-[calc(100dvh-56px)] md:h-screen bg-background overflow-hidden">
        {/* Continuous Sticky Header Bar */}
        <header className="hidden md:flex items-center justify-between h-14 px-6 bg-card border-b border-border z-30 print:hidden sticky top-0 flex-shrink-0">
          {/* Left: Breadcrumbs */}
          <div className="flex items-center gap-2 text-sm min-w-0">
            <span className="font-medium text-muted-foreground truncate">B.K. Engineering Works</span>
            <span className="text-muted-foreground/50">/</span>
            <span className="font-semibold text-foreground truncate">{currentPageTitle}</span>
          </div>

          {/* Right: Quick Jump Search, Notifications, Theme, Profile */}
          <div className="flex items-center gap-2.5">
            {/* Quick Command Search Bar */}
            <div className="relative w-64 lg:w-72" ref={searchRef}>
              <Search className="absolute left-3 top-1/2 -translate-y-1/2 text-muted-foreground w-3.5 h-3.5" strokeWidth={1.75} />
              <input
                ref={searchInputRef}
                type="text"
                value={searchQuery}
                onFocus={() => setIsSearchOpen(true)}
                onChange={(e) => {
                  setSearchQuery(e.target.value);
                  setIsSearchOpen(true);
                }}
                onKeyDown={(e) => {
                  if (e.key === "Enter" && filteredSearchItems.length > 0) {
                    router.push(filteredSearchItems[0].href);
                    setIsSearchOpen(false);
                    setSearchQuery("");
                  }
                }}
                placeholder="Jump to module..."
                className="w-full h-8.5 pl-8 pr-11 text-xs rounded-lg bg-muted/60 border border-border focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring/30 focus-visible:border-ring text-foreground placeholder:text-muted-foreground transition-colors"
              />
              <kbd className="absolute right-2 top-1/2 -translate-y-1/2 text-[10px] font-mono text-muted-foreground bg-card border border-border px-1.5 py-0.5 rounded">
                ⌘K
              </kbd>

              {isSearchOpen && (
                <div className="absolute left-0 right-0 mt-1.5 bg-card rounded-xl shadow-lg border border-border py-1.5 z-50">
                  <div className="px-3 py-1 text-[11px] font-medium text-muted-foreground">
                    Quick navigation
                  </div>
                  {filteredSearchItems.length === 0 ? (
                    <div className="px-3 py-3 text-xs text-muted-foreground text-center">
                      No matching modules
                    </div>
                  ) : (
                    filteredSearchItems.map((item) => {
                      const Icon = item.icon;
                      return (
                        <button
                          key={item.href}
                          type="button"
                          onClick={() => {
                            router.push(item.href);
                            setIsSearchOpen(false);
                            setSearchQuery("");
                          }}
                          className="w-full flex items-center justify-between px-3 py-2 text-xs font-medium text-foreground hover:bg-muted transition-colors cursor-pointer"
                        >
                          <span className="flex items-center gap-2.5">
                            <Icon size={14} strokeWidth={1.75} className="text-muted-foreground" />
                            {item.name}
                          </span>
                          <ArrowRight size={12} className="text-muted-foreground" />
                        </button>
                      );
                    })
                  )}
                </div>
              )}
            </div>

            {/* Notification Bell Dropdown */}
            <div className="relative" ref={notificationRef}>
              <button
                onClick={() => setShowNotifications(!showNotifications)}
                className="relative p-2 rounded-lg text-muted-foreground hover:text-foreground hover:bg-muted transition-colors cursor-pointer border border-transparent hover:border-border"
                title="Notifications"
                aria-label="Notifications"
              >
                <Bell size={17} strokeWidth={1.75} />
                {unreadNotifications > 0 && (
                  <span className="absolute top-1.5 right-1.5 w-2 h-2 bg-rose-500 rounded-full ring-2 ring-card" />
                )}
              </button>

              {showNotifications && (
                <div className="absolute right-0 mt-2 w-80 bg-card rounded-xl shadow-lg border border-border py-2 z-50">
                  <div className="px-4 py-2 border-b border-border flex items-center justify-between">
                    <h4 className="text-xs font-semibold text-foreground flex items-center gap-1.5">
                      <Bell size={13} className="text-amber-600 dark:text-amber-400" /> Notifications
                    </h4>
                    <span className="text-[11px] bg-amber-500/10 text-amber-700 dark:text-amber-400 font-medium px-2 py-0.5 rounded-md">
                      {unreadNotifications} unread
                    </span>
                  </div>
                  <div className="max-h-60 overflow-y-auto divide-y divide-border text-xs">
                    <div className="p-3 hover:bg-muted/50 transition-colors cursor-pointer flex gap-3">
                      <div className="p-1.5 rounded-lg bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 h-fit">
                        <CheckCircle2 size={14} />
                      </div>
                      <div>
                        <p className="font-medium text-foreground">Inspection Completed</p>
                        <p className="text-[11px] text-muted-foreground mt-0.5">Site material shipment verified</p>
                        <span className="text-[10px] text-muted-foreground/70 mt-1 block">2 hours ago</span>
                      </div>
                    </div>
                  </div>
                  <div className="px-4 py-1.5 border-t border-border text-center">
                    <button
                      onClick={() => setUnreadNotifications(0)}
                      className="text-xs font-medium text-primary dark:text-blue-400 hover:underline cursor-pointer"
                    >
                      Mark all as read
                    </button>
                  </div>
                </div>
              )}
            </div>

            {/* Theme Toggle Button */}
            <button
              onClick={toggleTheme}
              className="p-2 rounded-lg text-muted-foreground hover:text-foreground hover:bg-muted transition-colors cursor-pointer border border-transparent hover:border-border"
              title={theme === "light" ? "Switch to Dark Theme" : "Switch to Light Theme"}
              aria-label="Toggle Theme"
            >
              {theme === "light" ? <Moon size={17} strokeWidth={1.75} /> : <Sun size={17} strokeWidth={1.75} className="text-amber-400" />}
            </button>

            {/* User Profile Card Dropdown */}
            <div className="relative" ref={profileRef}>
              <button
                onClick={() => setShowProfileMenu(!showProfileMenu)}
                className="flex items-center gap-2 pl-1.5 pr-2.5 py-1 rounded-lg hover:bg-muted transition-colors border border-border/80 cursor-pointer"
              >
                <div className="w-7 h-7 rounded-full bg-primary/10 dark:bg-blue-500/15 text-primary dark:text-blue-400 font-semibold text-xs flex items-center justify-center overflow-hidden border border-border shrink-0">
                  {userAvatar ? (
                    /* eslint-disable-next-line @next/next/no-img-element */
                    <img src={userAvatar} alt="Avatar" className="w-full h-full object-cover" />
                  ) : (
                    displayUserName.substring(0, 2).toUpperCase()
                  )}
                </div>
                <span className="text-xs font-medium text-foreground hidden sm:block truncate max-w-[120px]">
                  {displayUserName}
                </span>
                <ChevronDown size={13} className="text-muted-foreground" />
              </button>

              {showProfileMenu && (
                <div className="absolute right-0 mt-2 w-56 bg-card rounded-xl shadow-lg border border-border py-1.5 z-50">
                  <div className="px-4 py-2.5 border-b border-border bg-muted/30">
                    <p className="text-xs font-semibold text-foreground">{displayUserName}</p>
                    <p className="text-[11px] text-muted-foreground truncate">{userEmail}</p>
                    <span className="mt-1 inline-block text-[10px] bg-primary/10 text-primary dark:bg-blue-500/15 dark:text-blue-400 font-medium px-2 py-0.5 rounded">
                      {userRole || "ADMIN"}
                    </span>
                  </div>
                  <div className="py-1 text-xs">
                    <Link
                      href="/profile"
                      onClick={() => setShowProfileMenu(false)}
                      className="flex items-center gap-2 px-4 py-2 text-foreground hover:bg-muted transition-colors"
                    >
                      <User size={14} strokeWidth={1.75} className="text-muted-foreground" />
                      <span>My Profile</span>
                    </Link>
                    <Link
                      href="/settings"
                      onClick={() => setShowProfileMenu(false)}
                      className="flex items-center gap-2 px-4 py-2 text-foreground hover:bg-muted transition-colors"
                    >
                      <Settings size={14} strokeWidth={1.75} className="text-muted-foreground" />
                      <span>Settings</span>
                    </Link>
                  </div>
                  <div className="border-t border-border pt-1">
                    <button
                      onClick={handleLogout}
                      className="w-full flex items-center gap-2 px-4 py-2 text-xs text-rose-600 dark:text-rose-400 hover:bg-rose-500/10 transition-colors text-left font-medium cursor-pointer"
                    >
                      <LogOut size={14} strokeWidth={1.75} />
                      <span>Sign Out</span>
                    </button>
                  </div>
                </div>
              )}
            </div>
          </div>
        </header>

        {/* Main Content Viewport */}
        <main className="flex-1 overflow-y-auto bg-background custom-scrollbar">
          <div className="p-4 sm:p-6 lg:p-8 max-w-7xl mx-auto w-full">
            {!userRole ? (
              <div className="flex flex-col items-center justify-center py-32">
                <Loader2 className="w-8 h-8 animate-spin text-primary" />
              </div>
            ) : isSiteManager && isCurrentPathAdminOnly ? (
              <div className="flex flex-col items-center justify-center text-center py-20 space-y-3">
                <ShieldAlert className="w-12 h-12 text-rose-500" />
                <h3 className="text-lg font-semibold text-foreground">Access Restricted</h3>
                <p className="text-sm text-muted-foreground max-w-sm">
                  You do not have administrative permission to view this section.
                </p>
              </div>
            ) : (
              children
            )}
          </div>
        </main>
      </div>
    </div>
  );
};
