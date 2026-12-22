package com.dnatechy.kallah.v05;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

final class Access {
    final String role;
    final int level;
    private final Set<String> writes=new HashSet<>();
    private final Set<String> screens=new HashSet<>();

    Access(String role){
        this.role=role;
        level=Arrays.asList("employee","senior_employee","manager","owner").indexOf(role);
        if(level<0)throw new IllegalArgumentException("Sign in again to refresh your access");
        allow("sale order kot ready settle quote customer booking",
              "home alerts help bill orders kitchen tables product expiry inventory settings printer sync");
        if(level>=1)allow("return payment","dues");
        if(level>=2)allow("supplier product purchase stock expense cash asset po maintenance attendance",
                         "reports trends ledger low categories purchases");
        if(level>=3)allow("staff branch","team devices journal");
        if(level>=1)writes.addAll(Arrays.asList("feedback","followup"));
        if(level>=2)writes.addAll(Arrays.asList("loyalty","vendorquote","assignment","warranty","lifecycle"));
        if(level>=3)writes.addAll(Arrays.asList("leave","payroll","incentive"));
    }
    private void allow(String events,String pages){
        writes.addAll(Arrays.asList(events.split(" ")));
        screens.addAll(Arrays.asList(pages.split(" ")));
        screens.addAll(writes);
    }
    boolean canWrite(String kind){return writes.contains(kind);}
    boolean canOpen(String page){return screens.contains(page);}
    String title(){return new String[]{"Employee","Senior employee","Manager","Owner"}[level];}
}
