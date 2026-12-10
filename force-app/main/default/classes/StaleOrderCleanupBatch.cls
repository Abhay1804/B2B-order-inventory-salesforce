public with sharing class StaleOrderCleanupBatch implements Database.Batchable<SObject>, Schedulable {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date cutoffDate = Date.today().addDays(-30);
        return Database.getQueryLocator([
            SELECT Id, Status__c, Order_Date__c
            FROM Purchase_Order__c
            WHERE Status__c = 'Draft'
              AND Order_Date__c < :cutoffDate
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Purchase_Order__c> scope) {
        for (Purchase_Order__c ord : scope) {
            ord.Status__c = 'Cancelled';
        }
        update scope;
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('StaleOrderCleanupBatch completed successfully.');
    }

    // Allows scheduling this batch job to run automatically every night
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new StaleOrderCleanupBatch(), 200);
    }
}