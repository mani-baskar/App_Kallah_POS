package com.dnatechy.kallah.v05;

/** Integer paise. Rate is in basis points. Round once per document. */
final class Pricing {
    static int scale(String unit){
        switch(unit.trim().toLowerCase(java.util.Locale.ROOT)){
            case "kg":case "kilogram":case "l":case "litre":case "liter":case "m":case "metre":case "meter":return 1000;
            default:return 1;
        }
    }
    static String smaller(String unit){
        if(scale(unit)==1)return "";
        char first=Character.toLowerCase(unit.charAt(0));
        return first=='k'?"g":first=='l'?"ml":"mm";
    }
    static int quantity(String input,int scale,int max){
        if(input.isEmpty())return 0;
        if(!input.matches("[0-9]{1,9}([.][0-9]{1,3})?"))throw new IllegalArgumentException("Enter a valid quantity");
        try{
            int value=new java.math.BigDecimal(input).multiply(java.math.BigDecimal.valueOf(scale)).intValueExact();
            if(value<=max)return value;
        }catch(ArithmeticException ignored){}
        throw new IllegalArgumentException(scale==1?"Enter a whole number within range":"Quantity exceeds range");
    }
    static String units(long qty,int scale){
        return java.math.BigDecimal.valueOf(qty,scale==1000?3:0).stripTrailingZeros().toPlainString();
    }
    static long lineTotal(long price,long qty,int scale){
        if((scale!=1&&scale!=1000)||price<0||price>100000000000L||qty<=0||qty>1000000)
            throw new IllegalArgumentException("Check quantity and price");
        return (price*qty+scale/2)/scale;
    }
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
