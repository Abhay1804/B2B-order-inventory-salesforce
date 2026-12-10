@isTest
private class StaleOrderCleanupBatchTest {

    @isTest
    static void testStaleDraftOrdersCancelled() {
        Account acc = new Account(Name = 'Batch Test Client');
        insert acc;

        Purchase_Order__c oldDraft = new Purchase_Order__c(
            Customer_Account__c = acc.Id,
            Order_Date__c = Date.today().addDays(-45),
            Status__c = 'Draft'
        );
        Purchase_Order__c recentDraft = new Purchase_Order__c(
            Customer_Account__c = acc.Id,
            Order_Date__c = Date.today(),
            Status__c = 'Draft'
        );
        insert new List<Purchase_Order__c>{ oldDraft, recentDraft };

        System.Test.startTest();
        Database.executeBatch(new StaleOrderCleanupBatch(), 200);
        System.Test.stopTest();

        Purchase_Order__c updatedOld = [SELECT Status__c FROM Purchase_Order__c WHERE Id = :oldDraft.Id];
        Purchase_Order__c updatedRecent = [SELECT Status__c FROM Purchase_Order__c WHERE Id = :recentDraft.Id];

        Assert.areEqual('Cancelled', updatedOld.Status__c, 'Draft older than 30 days should be Cancelled');
        Assert.areEqual('Draft', updatedRecent.Status__c, 'Recent Draft should remain Draft');
    }

    @isTest
    static void testScheduleBatch() {
        System.Test.startTest();
        String cronExp = '0 0 2 * * ?'; // Runs daily at 2:00 AM
        String jobId = System.schedule('Nightly Stale Order Cleanup Test', cronExp, new StaleOrderCleanupBatch());
        System.Test.stopTest();

        Assert.isNotNull(jobId, 'Scheduled job ID should not be null');
    }
}