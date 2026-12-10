public with sharing class CurrencyConverterService {

    @AuraEnabled
    public static Decimal convertAmount(Decimal amount, String fromCurrency, String toCurrency) {
        if (amount == null || String.isBlank(fromCurrency) || String.isBlank(toCurrency)) {
            throw new AuraHandledException('Amount and currency codes are required.');
        }
        if (fromCurrency.equalsIgnoreCase(toCurrency)) {
            return amount.setScale(2);
        }

        HttpRequest req = new HttpRequest();
        req.setEndpoint(
            'callout:Frankfurter_API/v2/rate/' +
            EncodingUtil.urlEncode(fromCurrency.toUpperCase(), 'UTF-8') + '/' +
            EncodingUtil.urlEncode(toCurrency.toUpperCase(), 'UTF-8')
        );
        req.setMethod('GET');
        req.setTimeout(10000);

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() == 200) {
            Map<String, Object> body = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
            Decimal rate = Decimal.valueOf(String.valueOf(body.get('rate')));
            return (amount * rate).setScale(2);
        }

        throw new AuraHandledException('Currency API error (Status ' + res.getStatusCode() + ').');
    }
}