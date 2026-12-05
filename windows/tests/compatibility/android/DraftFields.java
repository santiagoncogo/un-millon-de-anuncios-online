package com.unmillondeanuncios.app;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.*;

/** Only user-authored form content crosses an archive/account boundary. */
final class DraftFields {
    static final List<String> SUMMARY=Arrays.asList("category","subcategory","title","description","price","currency","condition","location","phone","whatsapp","extras","plan");
    static final Set<String> FORM=new HashSet<>(Arrays.asList("title","content","excerpt","category_id","subcategory_id","mv_condition","mv_price","mv_currency","mv_is_offer","mv_original_price","mv_offer_price","mv_country","mv_city","mv_address","mv_google_maps_url","mv_phone","mv_whatsapp","mv_email","needs_flyer","flyer_details","mv_tags","_uma_whatsapp","_uma_whatsapp_group","_uma_whatsapp_channel","_uma_facebook","_uma_instagram","_uma_tiktok","_uma_links_public","mv_accept_responsibility"));
    static Map<String,String> clean(Map<String,?> input,Collection<String> allowed)throws IOException{
        Map<String,String> result=new LinkedHashMap<>();long total=0;
        for(String name:allowed){Object value=input.get(name);if(value==null)continue;if(!(value instanceof String))throw new IOException("invalid form field");String text=(String)value;
            int bytes=text.getBytes(StandardCharsets.UTF_8).length;if(bytes>48_000||(total+=bytes)>64_000||text.indexOf('\0')>=0)throw new IOException("form too large");result.put(name,text);
        }
        // A restored copy must be reviewed and accepted again by its eventual publisher.
        if(result.containsKey("mv_accept_responsibility"))result.put("mv_accept_responsibility","");
        return result;
    }
    static String editorName(String field){switch(field){case "content":return "description";case "category_id":return "category";case "subcategory_id":return "subcategory";case "mv_city":return "location";case "mv_price":return "price";case "mv_currency":return "currency";case "mv_condition":return "condition";case "mv_phone":return "phone";case "mv_whatsapp":return "whatsapp";default:return field;}}
    static String scope(String verifiedScope,String accountToken,String guestScope,String guestToken,String expected){
        if(expected==null||expected.isEmpty())return "";
        if(!verifiedScope.isEmpty())return expected.equals(accountToken)?verifiedScope:"";
        return expected.equals(guestToken)?guestScope:"";
    }
    private DraftFields(){}
}
