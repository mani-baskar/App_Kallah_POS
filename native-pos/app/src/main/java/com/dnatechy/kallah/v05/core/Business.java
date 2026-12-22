package com.dnatechy.kallah.v05.core;

import java.util.*;
public enum Business {
    restaurant("Restaurant","Tables, kitchen tickets and takeaway","Menu",false),
    supermarket("Supermarket","Barcode, MRP, batches and stock","Products",true),
    pharmacy("Pharmacy","Batch number, expiry and MRP","Medicines",true),
    tea("Tea shop","Fast counter and token orders","Menu",false),
    bakery("Bakery","Counter, batches and pre-orders","Bakery items",true),
    retail("Retail","Products, customers and purchases","Products",true),
    vegetable_market("Vegetable market","Produce, supplier purchases and expenses","Produce",true),
    textiles("Textiles","Size, colour and variant stock","Garments",true),
    hardware("Hardware","SKU, stock and quotations","Products",true),
    wholesale("Wholesale","Bulk orders, purchases and customers","Products",true),
    service("Services","Service rates and bookings","Services",false),
    token("Parking & tokens","Token and counter billing","Rates",false),
    manufacturing("Manufacturing","Raw materials, products and stock","Items",true),
    custom("Other business","Sales, expenses and inventory","Items",true);
    public final String title,description,catalog;
    public final boolean stock;
    Business(String title,String description,String catalog,boolean stock){
        this.title=title;this.description=description;this.catalog=catalog;this.stock=stock;
    }
    public boolean dining(){return this==restaurant||this==tea||this==bakery;}
    public boolean batches(){return this==pharmacy||this==supermarket||this==bakery;}
    public String[] primary(){
        if(this==tea)return new String[]{"bill","orders","kitchen","product","cash","expense"};
        if(this==bakery)return new String[]{"bill","booking","orders","product","expiry","purchase"};
        if(this==pharmacy)return new String[]{"bill","expiry","product","low","purchase","supplier"};
        if(this==supermarket)return new String[]{"bill","product","inventory","low","purchase","sale"};
        if(this==hardware||this==wholesale)return new String[]{"quote","bill","customer","dues","purchase","supplier"};
        if(this==manufacturing)return new String[]{"product","purchase","stock","asset","maintenance","bill"};
        if(this==vegetable_market)return new String[]{"bill","purchase","supplier","expense","inventory","stock"};
        if(this==textiles)return new String[]{"bill","product","customer","quote","return","inventory"};
        if(dining())return new String[]{"bill","kitchen","product","orders","sale","expense"};
        if(this==service)return new String[]{"bill","booking","product","customer","quote","sale"};
        if(this==token)return new String[]{"bill","orders","product","sale","cash","expense"};
        return new String[]{"bill","product","purchase","customer","sale",batches()?"expiry":"quote"};
    }
}
