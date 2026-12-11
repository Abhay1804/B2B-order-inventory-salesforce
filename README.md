# B2B Order & Inventory Management System (Salesforce)

A full-stack Salesforce application designed to manage multi-warehouse inventory, automate B2B purchase order workflows, prevent overselling with bulkified Apex, and provide a real-time shopping cart UI using Lightning Web Components (LWC).

## Key Features

### 1. Data Model & Integrity
- **Custom Objects:** `Warehouse__c`, `Inventory_Item__c`, `Purchase_Order__c`, and `Order_Line_Item__c` linked to standard `Account` records.
- **Roll-Up Summaries & Formulas:** Automatic line-item totals (`Line_Total__c`) and order totals (`Total_Order_Amount__c`).
- **Validation Rules:** Enforces positive order quantities (`Prevent_Invalid_Quantity`) and locks records once shipped (`Prevent_Edit_After_Shipped`).

### 2. Declarative Automation 
- **Low Stock Email Alert (`B2B_App_Trigger_Flow`):** Record-Triggered Flow that notifies warehouse managers when an item's stock drops below its reorder threshold.
- **Quick Restock Wizard (`Quick_Restock_Wizard`):** Screen Flow exposed as a Quick Action on `Inventory_Item__c` for rapid stock replenishment.
- **High-Value Order Approval:** Multi-step Approval Process automatically routing Purchase Orders over 5,000 for manager sign-off and updating status upon approval.

### 3. Backend Automation (Bulkified Apex & Testing)
- **Order-to-Inventory Sync (`PurchaseOrderTrigger` & `PurchaseOrderTriggerHandler`):**
  - Automatically deducts stock when a Purchase Order moves to `Confirmed`.
  - Restores stock when a confirmed order is `Cancelled`.
  - Uses `FOR UPDATE` row locking to prevent race conditions and blocks overselling with clear validation errors.
  - Fully bulkified and verified with `PurchaseOrderTriggerTest` (including 200-record bulk testing).

### 4. Interactive Frontend UI (Lightning Web Components)
- **B2B Order Builder (`orderBuilderLwc` & `OrderBuilderController`):**
  - Live product catalog with real-time search (by Name or SKU) and category filtering.
  - Interactive shopping cart with stock-limit enforcement, quantity controls, live total calculation, and atomic transactional order creation (`Database.setSavepoint` / `Database.rollback`).

### 5. External Integration & Asynchronous Apex
- **Live Currency Conversion (`CurrencyConverterService`):** REST API callout via Named Credential (`Frankfurter_API`) with `HttpCalloutMock` unit tests (`CurrencyConverterServiceTest`).
- **Automated Stale Order Cleanup (`StaleOrderCleanupBatch`):** `Database.Batchable` + `Schedulable` job that cancels abandoned `Draft` orders older than 30 days, verified by `StaleOrderCleanupBatchTest`.

### 6. Analytics & Reporting
- **B2B Operations Dashboard:** Real-time visibility combining *Inventory Stock by Warehouse* (Bar Chart) and *Purchase Orders by Status* (Donut Chart).

---
## Screenshots

### Interactive Order Builder (LWC)
![B2B Order Builder LWC](screenshots/order-builder.png)

### B2B Operations Dashboard
![B2B Operations Dashboard](screenshots/dashboard.png)

### Purchase Order & Order Line Item Records
![Purchase Order Record](screenshots/purchase-order.png)
![Order Line Item Record](screenshots/order-line-item.png)

### Quick Restock Wizard (Screen Flow)
![Quick Restock Wizard Flow](screenshots/quick-restock-flow.png)

### Warehouses & Inventory Catalog
![Warehouses](screenshots/warehouses.png)
![Inventory Items](screenshots/inventory-items.png)

---

## Data Model (ERD)

```mermaid
erDiagram
    ACCOUNT ||--o{ PURCHASE_ORDER__c : places
    WAREHOUSE__c ||--o{ INVENTORY_ITEM__c : stores
    PURCHASE_ORDER__c ||--o{ ORDER_LINE_ITEM__c : contains
    INVENTORY_ITEM__c ||--o{ ORDER_LINE_ITEM__c : referenced_in
```

---

## Tech Stack

- **Platform:** Salesforce Lightning Platform
- **Frontend:** Lightning Web Components (LWC), JavaScript (ES6+), SLDS
- **Backend:** Apex (Triggers, Handler Pattern, Batch/Schedulable Apex, REST Callouts, Unit Testing)
- **Declarative:** Salesforce Flow (Record-Triggered & Screen Flows), Approval Processes, Validation Rules, Reports & Dashboards
- **Dev Tools:** Salesforce CLI (`sf`), VS Code, Git & GitHub

---

## Project Structure

```text
force-app/main/default/
├── classes/
│   ├── PurchaseOrderTriggerHandler.cls
│   ├── PurchaseOrderTriggerTest.cls
│   ├── OrderBuilderController.cls
│   ├── CurrencyConverterService.cls
│   ├── CurrencyConverterServiceTest.cls
│   ├── StaleOrderCleanupBatch.cls
│   └── StaleOrderCleanupBatchTest.cls
├── triggers/
│   └── PurchaseOrderTrigger.trigger
├── lwc/
│   └── orderBuilderLwc/
├── flows/
│   ├── B2B_App_Trigger_Flow.flow-meta.xml
│   └── Quick_Restock_Wizard.flow-meta.xml
└── objects/
    ├── Warehouse__c/
    ├── Inventory_Item__c/
    ├── Purchase_Order__c/
    └── Order_Line_Item__c/
```

---
