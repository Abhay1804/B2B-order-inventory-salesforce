@isTest
private class PurchaseOrderTriggerTest {

    @testSetup
    static void setupData() {
        Account acc = new Account(Name = 'Test B2B Client');
        insert acc;

        Warehouse__c wh = new Warehouse__c(
            Name = 'Test Hub',
            City__c = 'Delhi',
            State__c = 'Delhi',
            Manager__c = UserInfo.getUserId(),
            Active__c = true
        );
        insert wh;

        Inventory_Item__c item = new Inventory_Item__c(
            Name = 'Test Mouse',
            SKU__c = 'TM-001',
            Category__c = 'Electronics',
            Unit_Price__c = 500,
            Stock_Quantity__c = 500,
            Reorder_Threshold__c = 10,
            Warehouse__c = wh.Id
        );
        insert item;
    }

    @isTest
    static void testConfirmAndCancelOrder() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Inventory_Item__c item = [SELECT Id, Stock_Quantity__c FROM Inventory_Item__c LIMIT 1];

        Purchase_Order__c po = new Purchase_Order__c(Customer_Account__c = acc.Id, Status__c = 'Draft');
        insert po;

        Order_Line_Item__c oli = new Order_Line_Item__c(
            Purchase_Order__c = po.Id,
            Inventory_Item__c = item.Id,
            Quantity__c = 10,
            Unit_Price__c = 500
        );
        insert oli;

        System.Test.startTest();
        po.Status__c = 'Confirmed';
        update po;

        Inventory_Item__c afterConfirm = [SELECT Stock_Quantity__c FROM Inventory_Item__c WHERE Id = :item.Id];
        Assert.areEqual(490, afterConfirm.Stock_Quantity__c, 'Stock should deduct by 10 when confirmed');

        po.Status__c = 'Cancelled';
        update po;
        System.Test.stopTest();

        Inventory_Item__c afterCancel = [SELECT Stock_Quantity__c FROM Inventory_Item__c WHERE Id = :item.Id];
        Assert.areEqual(500, afterCancel.Stock_Quantity__c, 'Stock should restore to 500 when cancelled');
    }

    @isTest
    static void testInsufficientStockError() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Inventory_Item__c item = [SELECT Id FROM Inventory_Item__c LIMIT 1];

        Purchase_Order__c po = new Purchase_Order__c(Customer_Account__c = acc.Id, Status__c = 'Draft');
        insert po;

        Order_Line_Item__c oli = new Order_Line_Item__c(
            Purchase_Order__c = po.Id,
            Inventory_Item__c = item.Id,
            Quantity__c = 999,
            Unit_Price__c = 500
        );
        insert oli;

        System.Test.startTest();
        Boolean errorThrown = false;
        try {
            po.Status__c = 'Confirmed';
            update po;
        } catch (DmlException e) {
            errorThrown = e.getMessage().contains('Insufficient stock');
        }
        System.Test.stopTest();

        Assert.isTrue(errorThrown, 'Confirming an order above available stock should throw an error');
    }

    @isTest
    static void testBulkOrderConfirmation() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Inventory_Item__c item = [SELECT Id FROM Inventory_Item__c LIMIT 1];

        List<Purchase_Order__c> orders = new List<Purchase_Order__c>();
        for (Integer i = 0; i < 200; i++) {
            orders.add(new Purchase_Order__c(Customer_Account__c = acc.Id, Status__c = 'Draft'));
        }
        insert orders;

        List<Order_Line_Item__c> lineItems = new List<Order_Line_Item__c>();
        for (Purchase_Order__c po : orders) {
            lineItems.add(new Order_Line_Item__c(
                Purchase_Order__c = po.Id,
                Inventory_Item__c = item.Id,
                Quantity__c = 2,
                Unit_Price__c = 500
            ));
        }
        insert lineItems;

        System.Test.startTest();
        for (Purchase_Order__c po : orders) {
            po.Status__c = 'Confirmed';
        }
        update orders;
        System.Test.stopTest();

        Inventory_Item__c afterBulk = [SELECT Stock_Quantity__c FROM Inventory_Item__c WHERE Id = :item.Id];
        Assert.areEqual(100, afterBulk.Stock_Quantity__c, '200 orders x 2 qty = 400 deducted from 500');
    }
}