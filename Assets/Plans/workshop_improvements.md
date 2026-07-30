# Project Overview

- **Game Title**: Electronics Repair Tycoon
- **High-Level Concept**: Manage and expand an electronics repair shop, diagnostic stations, and hire technicians to repair phones, PCs, drones, and consoles.
- **Players**: Single player (Tycoon / Management)
- **Inspiration / Reference Games**: Hardware Shopping Tycoon, PC Building Simulator, Gas Station Simulator
- **Tone / Art Direction**: Clean, modern dark mode UI, professional workshop aesthetic.
- **Target Platform**: Standalone PC / WebGL
- **Screen Orientation / Resolution**: Landscape 1920x1080
- **Render Pipeline**: Universal Render Pipeline (URP)

---

# Game Mechanics

## Core Gameplay Loop
The player manages incoming repair orders. Devices (phones, PCs, consoles) arrive with specific repair demands. Players process these at their active workstations (Repair Benches). Completion yields financial rewards (€) and Reputation, which unlocks higher-value contracts and more advanced tools.

## Controls and Input Methods
- **Mouse / Touch click**: Navigation, upgrading, choosing contracts, and selecting devices to repair.
- **New Input System**: Standard cursor interaction.

---

# UI Design

A sleek, professional dark-themed UI containing:
- **Top HUD**: Money (€), Reputation, and Company Level.
- **Device Order Panel**: View incoming customer devices waiting for repair.
- **Workstation UI**: Shows current active repairs, progress slider, and upgrade buttons.

---

# Key Assets & Context

The following scripts will be introduced or enhanced:
- **`OrderManager.cs`** (New in Managers): Generates and manages repair orders (e.g. Broken phone, Corrupted PC).
- **`RepairOrder.cs`** (New in Data): Simple class containing runtime state of an active order.
- **`RepairBench.cs`** (Enhanced in Buildings): Accepts active orders to process them, transitioning from idle passive income to active simulation.
- **`OrderSlotUI.cs`** (New in UI): Visual representation of an order in the queue.

---

# Implementation Steps

## Option 1: Customer Repair Order System (Recommended)
This transitions the passive income bench into a realistic order pipeline. Customers request repairs on specific models (Phones, PCs, etc.) created from `RepairModelData`.

### Step 1: Create RepairOrder Data Structures
- **File**: `Assets/Scripts/Data/RepairOrder.cs`
- **Assigned role**: developer
- **Dependencies**: None
- **Parallelizable**: Yes
- **Description**: Defines a runtime instance of a repair request (target model, defect, remaining patience, repair reward, and material cost).

### Step 2: Implement OrderManager
- **File**: `Assets/Scripts/Managers/OrderManager.cs`
- **Assigned role**: developer
- **Dependencies**: Step 1
- **Parallelizable**: No
- **Description**: Generates new orders over time, tracks the customer queue, and notifies the UI.

### Step 3: Upgrade RepairBench to process Orders
- **File**: `Assets/Scripts/Buildings/Building.cs` (or specialized sub-class)
- **Assigned role**: developer
- **Dependencies**: Step 2
- **Parallelizable**: No
- **Description**: Benches can now be assigned a specific `RepairOrder`. When the timer ticks down, it completes the order, pays out the custom reward, and gains reputation.

### Step 4: UI Updates
- **File**: `Assets/Scripts/UI/UIManager.cs` & `Assets/Scripts/UI/OrderSlotUI.cs`
- **Assigned role**: developer
- **Dependencies**: Step 3
- **Parallelizable**: No
- **Description**: Create panel in scene to see incoming repair tickets, accept them, and allocate them to the repair bench.

---

# Verification & Testing

- **Order Generation Check**: Verify that a new order (e.g., "Repair Phone") spawns in the queue every 15-20 seconds.
- **Bench Assignment Check**: Confirm that clicking "Start Repair" begins the progress bar and consumes the necessary base repair material cost.
- **Payout and Save Check**: Verify that when repair finishes, custom rewards are added. Check that saving and loading correctly restores the active order.
