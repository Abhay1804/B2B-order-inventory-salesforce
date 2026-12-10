@isTest
private class CurrencyConverterServiceTest {

    private class MockCurrencyResponse implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"date":"2026-12-10","base":"INR","quote":"USD","rate":0.012}');
            res.setStatusCode(200);
            return res;
        }
    }

    @isTest
    static void testConvertAmountSuccess() {
        System.Test.setMock(HttpCalloutMock.class, new MockCurrencyResponse());

        System.Test.startTest();
        Decimal usdAmount = CurrencyConverterService.convertAmount(1000, 'INR', 'USD');
        System.Test.stopTest();

        Assert.areEqual(12.00, usdAmount, '1000 INR at 0.012 rate should equal 12.00 USD');
    }

    @isTest
    static void testSameCurrencyConversion() {
        System.Test.startTest();
        Decimal sameAmount = CurrencyConverterService.convertAmount(500, 'INR', 'INR');
        System.Test.stopTest();

        Assert.areEqual(500.00, sameAmount, 'Same currency should return original amount');
    }
}