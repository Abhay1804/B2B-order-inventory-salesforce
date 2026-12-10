public with sharing class OrderBuilderController {

    public class CartItemWrapper {
        @AuraEnabled public Id inventoryItemId;
        @AuraEnabled public Integer quantity;
        @AuraEnabled public Decimal unitPrice;
    }

    @AuraEnabled(cacheable=true)
    public static List<Inventory_Item__c> getInventoryItems(String searchKey, String category) {
        String searchPattern = String.isBlank(searchKey)
            ? '%'
            : '%' + String.escapeSingleQuotes(searchKey.trim()) + '%';

        if (String.isNotBlank(category) && category != 'All') {
            return [
                SELECT Id, Name, SKU__c, Category__c, Unit_Price__c, Stock_Quantity__c, Warehouse__r.Name
                FROM Inventory_Item__c
                WHERE (Name LIKE :searchPattern OR SKU__c LIKE :searchPattern)
                  AND Category__c = :category
                ORDER BY Name ASC
                LIMIT 100
            ];
        }

        return [
            SELECT Id, Name, SKU__c, Category__c, Unit_Price__c, Stock_Quantity__c, Warehouse__r.Name
            FROM Inventory_Item__c
            WHERE (Name LIKE :searchPattern OR SKU__c LIKE :searchPattern)
            ORDER BY Name ASC
            LIMIT 100
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Account> getAccounts() {
        return [SELECT Id, Name FROM Account ORDER BY Name ASC LIMIT 100];
    }

    @AuraEnabled
    public static Id createPurchaseOrder(Id accountId, String cartItemsJson) {
        if (accountId == null) {
            throw new AuraHandledException('Please select a Customer Account.');
        }

        List<CartItemWrapper> cartItems = (List<CartItemWrapper>) JSON.deserialize(
            cartItemsJson,
            List<CartItemWrapper>.class
        );

        if (cartItems == null || cartItems.isEmpty()) {
            throw new AuraHandledException('Your cart is empty. Add at least one item.');
        }

        Savepoint sp = Database.setSavepoint();
        try {
            Purchase_Order__c po = new Purchase_Order__c(
                Customer_Account__c = accountId,
                Order_Date__c = Date.today(),
                Status__c = 'Draft'
            );
            insert po;

            List<Order_Line_Item__c> lineItems = new List<Order_Line_Item__c>();
            for (CartItemWrapper item : cartItems) {
                lineItems.add(new Order_Line_Item__c(
                    Purchase_Order__c = po.Id,
                    Inventory_Item__c = item.inventoryItemId,
                    Quantity__c = item.quantity,
                    Unit_Price__c = item.unitPrice
                ));
            }
            insert lineItems;

            return po.Id;
        } catch (Exception e) {
            Database.rollback(sp);
            throw new AuraHandledException('Error creating order: ' + e.getMessage());
        }
    }
}