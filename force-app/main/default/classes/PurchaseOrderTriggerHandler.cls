public with sharing class PurchaseOrderTriggerHandler {

    public static void handleStatusChange(
        List<Purchase_Order__c> newOrders,
        Map<Id, Purchase_Order__c> oldOrderMap
    ) {
        Set<Id> confirmedOrderIds = new Set<Id>();
        Set<Id> cancelledOrderIds = new Set<Id>();

        // 1. Find orders that just changed to Confirmed or Cancelled
        for (Purchase_Order__c ord : newOrders) {
            Purchase_Order__c oldOrd = oldOrderMap.get(ord.Id);

            if (ord.Status__c == 'Confirmed' && oldOrd.Status__c != 'Confirmed') {
                confirmedOrderIds.add(ord.Id);
            } else if (ord.Status__c == 'Cancelled' && oldOrd.Status__c == 'Confirmed') {
                cancelledOrderIds.add(ord.Id);
            }
        }

        if (confirmedOrderIds.isEmpty() && cancelledOrderIds.isEmpty()) {
            return;
        }

        // 2. Fetch all Order Line Items in one single query (bulkified)
        Set<Id> allOrderIds = new Set<Id>();
        allOrderIds.addAll(confirmedOrderIds);
        allOrderIds.addAll(cancelledOrderIds);

        Map<Id, List<Order_Line_Item__c>> orderToItemsMap = new Map<Id, List<Order_Line_Item__c>>();
        Set<Id> inventoryItemIds = new Set<Id>();

        for (Order_Line_Item__c lineItem : [
            SELECT Id, Purchase_Order__c, Inventory_Item__c, Quantity__c
            FROM Order_Line_Item__c
            WHERE Purchase_Order__c IN :allOrderIds
        ]) {
            if (!orderToItemsMap.containsKey(lineItem.Purchase_Order__c)) {
                orderToItemsMap.put(lineItem.Purchase_Order__c, new List<Order_Line_Item__c>());
            }
            orderToItemsMap.get(lineItem.Purchase_Order__c).add(lineItem);
            inventoryItemIds.add(lineItem.Inventory_Item__c);
        }

        if (inventoryItemIds.isEmpty()) {
            return;
        }

        // 3. Fetch and lock Inventory Items with FOR UPDATE to prevent race conditions
        Map<Id, Inventory_Item__c> inventoryMap = new Map<Id, Inventory_Item__c>([
            SELECT Id, Name, Stock_Quantity__c
            FROM Inventory_Item__c
            WHERE Id IN :inventoryItemIds
            FOR UPDATE
        ]);

        Map<Id, Decimal> runningStockMap = new Map<Id, Decimal>();
        for (Inventory_Item__c inv : inventoryMap.values()) {
            runningStockMap.put(inv.Id, inv.Stock_Quantity__c);
        }

        Set<Id> modifiedInventoryIds = new Set<Id>();

        // 4. Process Confirmed Orders (validate stock first, then deduct)
        for (Purchase_Order__c ord : newOrders) {
            if (!confirmedOrderIds.contains(ord.Id)) {
                continue;
            }

            List<Order_Line_Item__c> items = orderToItemsMap.get(ord.Id);
            if (items == null) {
                continue;
            }

            Map<Id, Decimal> requestedByItem = new Map<Id, Decimal>();
            for (Order_Line_Item__c li : items) {
                Decimal currentReq = requestedByItem.containsKey(li.Inventory_Item__c)
                    ? requestedByItem.get(li.Inventory_Item__c)
                    : 0;
                requestedByItem.put(li.Inventory_Item__c, currentReq + li.Quantity__c);
            }

            Boolean hasError = false;
            for (Id invId : requestedByItem.keySet()) {
                Decimal available = runningStockMap.get(invId);
                Decimal requested = requestedByItem.get(invId);

                if (available < requested) {
                    String itemName = inventoryMap.get(invId).Name;
                    ord.addError(
                        'Insufficient stock for ' + itemName +
                        '. Available: ' + available + ', Requested: ' + requested
                    );
                    hasError = true;
                    break;
                }
            }

            if (!hasError) {
                for (Id invId : requestedByItem.keySet()) {
                    runningStockMap.put(invId, runningStockMap.get(invId) - requestedByItem.get(invId));
                    modifiedInventoryIds.add(invId);
                }
            }
        }

        // 5. Process Cancelled Orders (add stock back)
        for (Purchase_Order__c ord : newOrders) {
            if (!cancelledOrderIds.contains(ord.Id)) {
                continue;
            }

            List<Order_Line_Item__c> items = orderToItemsMap.get(ord.Id);
            if (items == null) {
                continue;
            }

            for (Order_Line_Item__c li : items) {
                runningStockMap.put(
                    li.Inventory_Item__c,
                    runningStockMap.get(li.Inventory_Item__c) + li.Quantity__c
                );
                modifiedInventoryIds.add(li.Inventory_Item__c);
            }
        }

        // 6. Save all updated Inventory Items in one single update
        if (!modifiedInventoryIds.isEmpty()) {
            List<Inventory_Item__c> itemsToUpdate = new List<Inventory_Item__c>();
            for (Id invId : modifiedInventoryIds) {
                itemsToUpdate.add(new Inventory_Item__c(
                    Id = invId,
                    Stock_Quantity__c = runningStockMap.get(invId)
                ));
            }
            update itemsToUpdate;
        }
    }
}