package com.dnatechy.kallah.v05;

/** Integer paise. Rate is in basis points. Round once per document. */
final class Pricing {
    final long subtotal,discount,tax,total;
    final int rate;
    Pricing(long gross,long less,int bps){
        if(gross<0||gross>100000000000L||less<0||less>gross||bps<0||bps>10000)
            throw new IllegalArgumentException("Check the amount, discount and tax rate");
        subtotal=gross;discount=less;rate=bps;
        tax=((gross-less)*bps+5000)/10000;
        total=gross-less+tax;
        if(total>100000000000L)throw new IllegalArgumentException("Split this bill");
    }
}
