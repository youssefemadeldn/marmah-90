**Date:** 2026-12-13
**Status:** under discussion, not agreed
**Source:** Telegram file from Emad at 1:57 PM

---

# Marmah 90 — Complete System Architecture, Domain Model, UI/UX & App Store Distribution Context

**Document Date:** December 2026  
**Target Audience:** Coding Agents, Backend/Mobile/Frontend Engineers, Product Owners  
**Purpose:** Exhaustive, unsummarized technical and business context covering the true domain hierarchy of **Marmah 90**, the correction of prior assumptions regarding **Kafr El Regalt Club**, multi-tenant backend isolation, UI/UX co-branding rules across all three client applications (Club Admin Mobile App, Player Mobile App, and the upcoming Angular Super-Admin Web Portal), and the two-phase Apple App Store distribution strategy (TestFlight now -> Public App Store next).

---

## 1. Critical Domain Correction & True Business Hierarchy

### 1.1 Previous Misconception (Must Be Corrected in Code & Mental Model)
* Previously, both the coding agent and architectural notes operated under the mistaken assumption that **Marmah 90** was a single sports club/venue and that the current open slots in the database belonged directly to Marmah 90 as a standalone facility.
* **Correction:** **Marmah 90 is NOT a club.** Marmah 90 is the **parent company and multi-tenant B2B2C SaaS platform** that hosts, manages, and connects multiple independent sports clubs and venues.
* **Current Live Data Ownership:** All current open pitches/courts, time slots, and operational booking data currently existing in the codebase belong specifically to **Kafr El Regalt Club** — which is the **first onboarded club (tenant)** operating under the Marmah 90 platform.

### 1.2 True Entity Hierarchy
1. **Platform / Parent Company (`Marmah 90`):**
   * The overarching technology company and multi-tenant SaaS ecosystem.
   * Owns the platform infrastructure, unified design system, marketplace discovery experience, and global super-administration.
   * Built for continuous evolution: the platform will continuously expand with richer features over time and is **not** limited solely to basic pitch/slot booking.
2. **Tenants / Clubs (`Club` entities — e.g., `Kafr El Regalt Club`, plus future clubs):**
   * Independent sports clubs/venues onboarded onto Marmah 90.
   * **Kafr El Regalt Club** is the inaugural launch partner/tenant on the platform.
   * As the business scales, additional independent clubs across different locations will be onboarded onto Marmah 90 without requiring separate mobile apps or custom builds.
3. **End Users (`Roles`):**
   * **Marmah 90 Super-Admins:** Internal company administrators managing the entire Marmah 90 ecosystem via the Angular Web Portal.
   * **Club Admins / Staff:** Employees and managers belonging strictly to **one specific club** (e.g., Kafr El Regalt staff), managing only their club's daily operations via the Admin Mobile App.
   * **Players:** General public consumers using the Player Mobile App to browse, explore, and book slots across **any and all active clubs** hosted on Marmah 90.

---

## 2. Ecosystem Architecture: The Three Client Applications

The Marmah 90 platform consists of **three distinct frontend applications** connected to a single unified multi-tenant backend:

### Application 1: Marmah 90 Super-Admin Web Portal (Upcoming — Angular)
* **Technology Stack:** Web Application built with **Angular**.
* **Target Users:** Internal Marmah 90 company executives, operations managers, and platform administrators (`SUPER_ADMIN` role).
* **Purpose & Scope:** Global, cross-tenant management and governance of the entire Marmah 90 company.
* **Core Responsibilities:**
  * **Club Onboarding & Lifecycle Management:** Create, configure, activate, suspend, or edit club profiles (such as Kafr El Regalt Club and all future partner clubs), including uploading club logos, setting club names, locations, metadata, and operational rules.
  * **Club Admin Account Provisioning:** Create and assign `CLUB_ADMIN` credentials mapped strictly to a specific `club_id`.
  * **Platform-Wide Visibility:** View cross-club analytics, total bookings, revenue/commission metrics, user activity, and system health across all clubs under Marmah 90.
  * **Platform Configuration & Feature Rollouts:** Manage global settings, feature flags, and new platform capabilities as Marmah 90 expands beyond basic slot reservations.

---

### Application 2: Club Admin Mobile App (iOS & Android)
* **Target Users:** Club managers, receptionists, and operational staff (`CLUB_ADMIN` role).
* **Strict Single-Club Data Scope (Tenant Isolation):**
  * Each Club Admin account is strictly bound to **one and only one club (`club_id`)**.
  * A Club Admin for **Kafr El Regalt Club** can **only** view, create, update, cancel, or manage pitches, time slots, schedules, bookings, and staff operations belonging to **Kafr El Regalt Club**.
  * They must have **zero visibility and zero API access** to any data belonging to other clubs on the Marmah 90 platform.
  * We do **not** build separate standalone apps per club; all clubs share this single unified Admin Mobile App binary, separated logically and securely via multi-tenant authentication and `club_id` scoping.
* **UI/UX & Co-Branding Specification (CRITICAL):**
  * **Preserve Marmah 90 Brand Theme & Design System:** Do **NOT** implement dynamic per-club color palettes, custom fonts, or white-label UI skins. The app's primary colors, secondary accents, typography, navigation structure, components, and overall visual identity must remain **100% Marmah 90's brand identity**.
  * **Dynamic Club Identity Injection (Logo + Name Only):** Upon authentication, the app must read the logged-in admin's associated club profile (`club_name` and `club_logo_url`) and dynamically display:
    * The **Club's Name** (e.g., *"Kafr El Regalt Club"*)
    * The **Club's Logo**
    in prominent contextual areas (such as the dashboard top bar/header, side drawer, or profile header) so club staff immediately recognize they are operating inside their club's workspace while inside the Marmah 90 Admin App.

---

### Application 3: Player Mobile App (iOS & Android)
* **Target Users:** General public / sports players (`PLAYER` role).
* **Cross-Club Marketplace Scope:**
  * Unlike Club Admins (who are locked to one club), **Players are NOT restricted to a single club**.
  * Players can freely explore, search, filter, compare, and book open slots from **any active club** registered under the Marmah 90 platform (starting with Kafr El Regalt Club today, and seamlessly displaying new clubs as they onboard).
* **UI/UX & Marketplace Experience Specification:**
  * **Unified Marmah 90 Platform Experience:** Marmah 90 acts as the unified consumer marketplace brand. The entire Player App maintains **Marmah 90's consistent colors, UI components, navigation, and UX flow** across every screen—do **not** shift the app's color scheme when a user views different clubs.
  * **Club Identity Representation in Marketplace:**
    * When browsing clubs or selecting a venue to book, each club is presented as a distinct venue entity showcasing its **Club Name**, **Club Logo**, cover/facility photos, location/address, amenities, and available pitches/slots.
    * Inside a specific club's detail or booking screen, the club's **Logo and Name** are clearly displayed at the top of the venue profile so the player always knows which club they are booking with, while the surrounding UI controls, buttons, and theme remain unmistakably **Marmah 90**.
  * **Codebase Refactoring Mandate for Player App:**
    * Audit the entire Player App codebase to ensure **nothing assumes a single club** and **nothing hardcodes "Kafr El Regalt" or "Marmah 90" as a venue name**.
    * Home feeds, club discovery lists, search filters, pitch/court lists, available slot queries, and booking confirmation screens must all dynamically fetch and group data by `club_id`.

---

## 3. Backend & Database Architectural Requirements (Action Items for Coding Agent)

To support this multi-tenant architecture cleanly and prepare for continuous feature growth, the backend must enforce the following rules:

### 3.1 Multi-Tenant Data Modeling (`club_id` Scoping)
1. **First-Class `Club` Table/Collection:**
   * Must store: `id` (`club_id`), `name`, `logo_url`, `description`, `address/location`, `coordinates`, `contact_info`, `status` (`ACTIVE`, `INACTIVE`, `PENDING`), `created_at`, and extensible `settings/metadata` JSON fields for future features.
2. **Retroactive Data Migration / Seed Alignment:**
   * Ensure the existing Kafr El Regalt Club data in the database is properly instantiated as a `Club` record (`Kafr El Regalt Club`), and verify that **every existing pitch/court, time slot, reservation/booking, and admin user** is explicitly linked via foreign key to `Kafr El Regalt Club`'s `club_id`.
3. **Strict Foreign Key Enforcement:**
   * Every operational entity (`Pitches/Courts`, `TimeSlots`, `Bookings`, `ClubAdmins`, `ClubSchedules`, `PricingRules`, etc.) must contain a non-nullable `club_id` reference.

### 3.2 Authentication, Authorization & Tenant Isolation Middleware
1. **JWT / Session Token Claims:**
   * `SUPER_ADMIN` token: `{ user_id, role: "SUPER_ADMIN" }`
   * `CLUB_ADMIN` token: `{ user_id, role: "CLUB_ADMIN", club_id: "<uuid>" }`
   * `PLAYER` token: `{ user_id, role: "PLAYER" }`
2. **Endpoint Guards:**
   * **Club Admin Endpoints (`/api/admin/...`):** Middleware must automatically extract `club_id` from the authenticated `CLUB_ADMIN`'s token/session—never trust a `club_id` passed blindly in the request body or query params without verifying `token.club_id === target_club_id`. All database queries for admins must include `WHERE club_id = current_admin.club_id`.
   * **Super-Admin Endpoints (`/api/super-admin/...`):** Restricted strictly to `role === "SUPER_ADMIN"` (used by the Angular Web Portal) with full cross-tenant read/write privileges.
   * **Player Endpoints (`/api/player/...` or `/api/public/...`):** Allow querying all `ACTIVE` clubs (`GET /clubs`), filtering slots by `club_id`, date, sport type, or location (`GET /clubs/:clubId/slots`), and creating bookings tied to both `player_id` and `club_id`.

### 3.3 Login & Hydration Payloads
* When a `CLUB_ADMIN` logs into the Admin Mobile App, the login / `/me` response must return both user details and the club's branding metadata so the UI can immediately render the co-branded header:
  ```json
  {
    "user": {
      "id": "admin_123",
      "name": "Ahmed Hassan",
      "role": "CLUB_ADMIN"
    },
    "club": {
      "id": "club_kafr_el_regalt_01",
      "name": "Kafr El Regalt Club",
      "logo_url": "https://cdn.marmah90.com/clubs/kafr-el-regalt/logo.png",
      "status": "ACTIVE"
    }
  }
  ```

---

## 4. Apple App Store Rejection Analysis & Two-Phase Distribution Plan

### 4.1 Why Apple Rejected the Admin App (`Guideline 3.2 - Business`)
* **Apple's Rule:** Guideline 3.2 ("Other Business Model Issues") prohibits publishing internal, single-organization staff apps on the **Public App Store**, which is reserved for apps that serve external customers or multiple independent businesses.
* **What Happened:** Because the initial Admin App build only showed one club's operations with no visible multi-tenant SaaS context or public club onboarding mechanism, Apple's review team interpreted it as an internal staff tool built exclusively for a single business.
* **Why Our True Business Model Solves This:** Because **Marmah 90** is actually a **multi-tenant B2B2C SaaS platform** serving multiple independent sports clubs (starting with Kafr El Regalt Club) alongside a public multi-club Player App, the Admin App **does** qualify for the Public App Store once the multi-club architecture and public onboarding entry points are visible in the build.

### 4.2 Agreed Execution Roadmap

#### Phase 1: Immediate Internal Operations via Apple TestFlight (Current Build)
* **Objective:** Enable **Kafr El Regalt Club** staff to immediately install and use the Admin Mobile App on iOS for daily pitch and slot management without losing weeks to App Store review delays.
* **Action:**
  * Upload and distribute the current Admin App build through **Apple TestFlight** (Internal or External Testing group).
  * TestFlight supports up to 10,000 testers, allows 90-day renewable builds, undergoes streamlined review, and does not enforce Public App Store Guideline 3.2 storefront restrictions.
* **CRITICAL GUARDRAIL — DO NOT USE UNLISTED DISTRIBUTION:**
  * Do **not** submit a request to convert the app to Apple's *Unlisted App Distribution*. Converting an app to Unlisted in App Store Connect is **permanent and irreversible**, which would lock the current `Bundle ID` out of the Public App Store forever and force creating a brand-new App ID later.
* **CRITICAL GUARDRAIL — IGNORE ENTERPRISE PROGRAM:**
  * Do **not** pursue the $299/year Apple Developer Enterprise Program (requires 100+ employees, D-U-N-S verification, and strict enterprise-only eligibility).

#### Phase 2: Public App Store Submission (Next Version — Full Multi-Tenant SaaS)
* **Objective:** Publish both the **Marmah 90 Admin App** and **Marmah 90 Player App** publicly on the Apple App Store once the multi-tenant updates, co-branded UI, and Angular Super-Admin onboarding workflows are in place.
* **Mandatory Checklist Before Submitting Admin App to Public App Store:**
  1. **Public Onboarding Entry Point on Login Screen (Crucial for Guideline 3.2):**
     * The Admin App's unauthenticated login screen must **not** be a dead-end wall.
     * Add a visible, functional button/link such as **"Register Your Club"** or **"Partner With Marmah 90 / Request Club Account"** that opens an in-app club registration/inquiry form (or links directly to the Marmah 90 club onboarding page). This proves to Apple reviewers that any sports club operator can apply to join the platform.
  2. **Co-Branded UI Verification:**
     * Verify that the Admin App uses **Marmah 90** branding/colors globally while dynamically loading the logged-in club's **Name and Logo** (e.g., Kafr El Regalt Club) from the backend rather than hardcoding any single club's identity.
  3. **App Store Connect Metadata Alignment:**
     * **App Name & Subtitle:** Position clearly as the **Marmah 90 — Club & Venue Management** SaaS app for sports club operators, not a single club's private internal app.
     * **Screenshots & Description:** Highlight that Marmah 90 empowers sports clubs and venue owners across the region to manage pitches, schedules, and player bookings, working in tandem with the public Marmah 90 Player App.
  4. **Explicit App Review Notes & Demo Account:**
     * Provide Apple reviewers with active demo credentials for a Club Admin account (e.g., Kafr El Regalt Club test admin) and include the following explanation in **App Review Notes**:
       > *"Marmah 90 is a multi-tenant B2B2C SaaS platform and marketplace for sports clubs and venues. Multiple independent clubs onboard onto Marmah 90 to manage their facilities, schedules, and reservations—each club receives isolated administrative access scoped strictly to its own venue data (starting with our launch partner club, Kafr El Regalt Club, with additional clubs onboarding via our web portal and the 'Register Your Club' flow on the login screen). General public players discover and book slots across all partner clubs using our companion Marmah 90 Player App."*

---

## 5. Summary Checklist for the Coding Agent

* [ ] **Backend Multi-Tenancy:** Ensure `Club` is a top-level tenant entity; migrate/verify all current slots, pitches, and bookings under `Kafr El Regalt Club`'s `club_id`.
* [ ] **Backend RBAC & Guards:** Enforce strict `club_id` isolation on all `CLUB_ADMIN` endpoints; support cross-club queries for `PLAYER` endpoints; prepare `SUPER_ADMIN` endpoints for the Angular portal.
* [ ] **Admin Mobile App (UI/UX):** Keep **Marmah 90** colors and design system unchanged; dynamically render logged-in club's **Name** and **Logo** from login payload; add **"Register Your Club"** entry point on the login screen before Phase 2 Public App Store submission.
* [ ] **Player Mobile App (UI/UX & Queries):** Remove any hardcoded single-club assumptions; allow browsing and booking across all active clubs under Marmah 90; keep Marmah 90 theme colors while displaying each club's **Name and Logo** on club cards and booking screens.
* [ ] **Angular Super-Admin Web Portal:** Architect web portal for `SUPER_ADMIN` users to onboard new clubs, upload club logos, provision `CLUB_ADMIN` accounts, and oversee the entire Marmah 90 company.
* [ ] **iOS Release Execution:** Deploy current Admin build to **TestFlight** immediately for Kafr El Regalt staff; keep `Bundle ID` eligible for Public App Store; submit publicly in Phase 2 once multi-club features and onboarding UI are live.