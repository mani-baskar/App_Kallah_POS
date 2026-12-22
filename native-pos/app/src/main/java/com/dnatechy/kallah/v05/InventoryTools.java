package com.dnatechy.kallah.v05;

import com.dnatechy.kallah.v05.core.Business;
import org.json.JSONObject;
import java.time.LocalDate;
import java.util.*;
import java.io.*;
import java.util.zip.*;
import java.nio.charset.StandardCharsets;
import org.xmlpull.v1.XmlPullParser;
import static com.dnatechy.kallah.v05.core.Json.*;

/** Each local demo has its own encrypted journal. No samples enter a real shop. */
final class InventoryTools {
    static void demo(MainActivity app){
        if(!app.preview||!app.db.rows("product",1).isEmpty())return;
        String rows;
        switch(app.business){
            case restaurant:rows="Idli set|35|plate;Masala dosa|75|plate;Pongal|55|plate;Meals|125|plate;Lime soda|35|glass;Filter coffee|25|cup";break;
            case bakery:rows="Milk bread|45|loaf;Egg puff|22|pc;Black forest|750|kg;Butter biscuit|280|kg;Veg roll|45|pc";break;
            case tea:rows="Tea|12|cup;Coffee|18|cup;Ginger tea|15|cup;Bajji|10|pc;Vadai|12|pc";break;
            case pharmacy:rows="Cotton roll|48|pc;Bandage|32|pc;Hand wash|110|bottle;Face mask|10|pc";break;
            case supermarket:rows="Rice|65|kg;Sunflower oil|135|L;Milk|28|pack;Bread|45|loaf;Wheat flour|52|kg";break;
            case vegetable_market:rows="Tomato|45.50|kg;Carrot|56|kg;Potato|34|kg;Onion|40|kg;Coriander|10|bunch";break;
            case hardware:rows="Copper wire|48|m;Paint|320|L;Hinges|120|pair;Screw set|25|box";break;
            case textiles:rows="Cotton · Blue|150|m;Oxford shirt · M|899|pc;Oxford shirt · L|899|pc;Jeans · 32|1050|pc";break;
            case wholesale:rows="Sugar|1850|bag;Rice|1450|bag;Cumin|375|kg;Tea powder|325|kg";break;
            case token:rows="Bike parking|20|token;Car parking|50|token;Day pass|100|pass";break;
            case manufacturing:rows="Cotton yarn|230|kg;Woven fabric|125|m;Carton|10|pc";break;
            case service:rows="Consultation|250|visit;Installation|550|job;Maintenance|350|visit";break;
            case retail:rows="Notebook|40|pc;Blue pen|10|pc;Lunch box|220|pc;A4 paper|290|pack";break;
            default:rows="Product A|50|pc;Product B|120|pc;Consultation|300|visit";
        }
        try{
            List<JSONObject> seed=new ArrayList<>();int i=0;
            for(String item:rows.split(";")){
                String[] fields=item.split("[|]");String unit=fields[2];
                int scale=Pricing.scale(unit);
                JSONObject product=event("product",fields[0],paise(fields[1])).put("unit",unit)
                    .put("scale",scale).put("track",app.business.stock).put("barcode","100"+(++i))
                    .put("stock",app.business.stock?25*scale:0).put("minimum",2*scale)
                    .put("category",app.business.catalog);
                if(app.business.batches())product.put("batch","D-"+i).put("expiry",LocalDate.now().plusMonths(3).toString());
                seed.add(product);
            }
            app.db.importProducts(seed);
        }catch(Exception ex){app.ui.say("Sample items unavailable. You can still add your own.");}
    }
    private static final String SHEET_NS="http://schemas.openxmlformats.org/spreadsheetml/2006/main";
    private static final String REL="http://schemas.openxmlformats.org/officeDocument/2006/relationships";
    private static void part(ZipOutputStream out,String path,String body)throws IOException{
        out.putNextEntry(new ZipEntry(path));
        out.write(body.getBytes(StandardCharsets.UTF_8));out.closeEntry();
    }
    /** Single-sheet inventory exchange. Barcode, expiry and batch stay text even in Excel. */
    static void workbook(OutputStream output,String csv)throws IOException{
        try(ZipOutputStream out=new ZipOutputStream(output)){
            part(out,"[Content_Types].xml","<Types xmlns='http://schemas.openxmlformats.org/package/2006/content-types'>"+
                "<Default Extension='rels' ContentType='application/vnd.openxmlformats-package.relationships+xml'/>"+
                "<Default Extension='xml' ContentType='application/xml'/>"+
                "<Override PartName='/xl/workbook.xml' ContentType='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml'/>"+
                "<Override PartName='/xl/worksheets/sheet1.xml' ContentType='application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml'/></Types>");
            String rel="<Relationships xmlns='http://schemas.openxmlformats.org/package/2006/relationships'><Relationship Id='rId1' Type='"+REL;
            part(out,"_rels/.rels",rel+"/officeDocument' Target='xl/workbook.xml'/></Relationships>");
            part(out,"xl/_rels/workbook.xml.rels",rel+"/worksheet' Target='worksheets/sheet1.xml'/></Relationships>");
            part(out,"xl/workbook.xml","<workbook xmlns='"+SHEET_NS+"' xmlns:r='"+REL+"'><sheets><sheet name='Stock' sheetId='1' r:id='rId1'/></sheets></workbook>");
            StringBuilder xml=new StringBuilder("<worksheet xmlns='"+SHEET_NS+"'><sheetViews><sheetView workbookViewId='0'>"+
                "<pane ySplit='1' topLeftCell='A2' state='frozen'/></sheetView></sheetViews>"+
                "<cols><col min='1' max='1' width='32' customWidth='1'/><col min='2' max='11' width='18' customWidth='1'/></cols><sheetData>");
            BufferedReader reader=new BufferedReader(new StringReader(csv.replace("\ufeff","")));int n=0;
            for(String line;(line=reader.readLine())!=null;){
                n++;xml.append("<row r='").append(n).append("'>");
                List<String> values=Catalog.cells(line);
                for(int i=0;i<values.size();i++){
                    String v=values.get(i);
                    xml.append("<c r='").append((char)('A'+i)).append(n).append("'");
                    if(n>1&&(i==1||i==5||i==6||i==7||i==8)&&v.matches("-?[0-9]+([.][0-9]+)?"))
                        xml.append("><v>").append(v).append("</v></c>");
                    else xml.append(" t='inlineStr'><is><t>").append(v.replace("&","&amp;").replace("<","&lt;").replace(">","&gt;"))
                        .append("</t></is></c>");
                }
                xml.append("</row>");
            }
            xml.append("</sheetData><autoFilter ref='A1:K").append(n).append("'/></worksheet>");
            part(out,"xl/worksheets/sheet1.xml",xml.toString());
        }
    }
    private static XmlPullParser parser(byte[] input)throws Exception{
        String raw=StandardCharsets.UTF_8.newDecoder().decode(java.nio.ByteBuffer.wrap(input)).toString();
        if(raw.contains("<!DOCTYPE")||raw.contains("<!ENTITY"))throw new IllegalArgumentException("Unsupported workbook XML");
        XmlPullParser parser=android.util.Xml.newPullParser();
        parser.setInput(new StringReader(raw));
        return parser;
    }
    static String readWorkbook(byte[] data)throws Exception{
        byte[] strings=null,sheet=null;
        try(ZipInputStream in=new ZipInputStream(new ByteArrayInputStream(data))){
            int left=8*1024*1024,files=0;
            for(ZipEntry entry;(entry=in.getNextEntry())!=null;){
                if(++files>100)throw new IllegalArgumentException("Too many workbook parts");
                String path=entry.getName();
                ByteArrayOutputStream part=new ByteArrayOutputStream();
                byte[] block=new byte[8192];
                for(int n;(n=in.read(block))!=-1;){
                    if((left-=n)<0)throw new IllegalArgumentException("Workbook too large");
                    part.write(block,0,n);
                }
                if(path.equals("xl/sharedStrings.xml"))strings=part.toByteArray();
                if(path.equals("xl/worksheets/sheet1.xml"))sheet=part.toByteArray();
                if(path.startsWith("xl/worksheets/sheet")&&!path.equals("xl/worksheets/sheet1.xml"))
                    throw new IllegalArgumentException("Use a single stock worksheet");
            }
        }
        if(sheet==null)throw new IllegalArgumentException("Use the KALLAH Excel template");
        List<String> pool=new ArrayList<>();
        if(strings!=null){
            XmlPullParser x=parser(strings);StringBuilder value=new StringBuilder();
            for(int event=x.next();event!=XmlPullParser.END_DOCUMENT;event=x.next()){
                if(event==XmlPullParser.START_TAG&&"si".equals(x.getName()))value.setLength(0);
                if(event==XmlPullParser.START_TAG&&"t".equals(x.getName()))value.append(x.nextText());
                if(event==XmlPullParser.END_TAG&&"si".equals(x.getName())){
                    if(value.length()>100||pool.size()>=6000)throw new IllegalArgumentException("Check workbook values");
                    pool.add(value.toString());
                }
            }
        }
        XmlPullParser x=parser(sheet);
        StringBuilder csv=new StringBuilder();String[] row=new String[11];
        String type=null;int index=-1,rows=0;StringBuilder value=new StringBuilder();
        for(int event=x.next();event!=XmlPullParser.END_DOCUMENT;event=x.next()){
            String tag=x.getName();
            if(event==XmlPullParser.START_TAG){
                if("row".equals(tag)){Arrays.fill(row,"");index=-1;}
                if("c".equals(tag)){
                    String ref=x.getAttributeValue(null,"r");
                    if(ref!=null&&!ref.matches("[A-K][1-9][0-9]*"))throw new IllegalArgumentException("Use columns A to K");
                    index=ref==null?index+1:ref.charAt(0)-'A';value.setLength(0);
                    type=x.getAttributeValue(null,"t");
                    if(index>10||"e".equals(type))throw new IllegalArgumentException("Check cell "+ref);
                }
                if("f".equals(tag))throw new IllegalArgumentException("Paste values instead of formulas");
                if("v".equals(tag)||"t".equals(tag))value.append(x.nextText());
            }else if(event==XmlPullParser.END_TAG&&"c".equals(tag)){
                String cell=value.toString().trim();
                if("s".equals(type))cell=pool.get(Integer.parseInt(cell));
                if(cell.length()>100||index<0)throw new IllegalArgumentException("Check workbook columns");
                if(index==10&&cell.matches("[0-9]{5}"))cell=LocalDate.of(1899,12,30).plusDays(Long.parseLong(cell)).toString();
                row[index]=cell;
            }else if(event==XmlPullParser.END_TAG&&"row".equals(tag)){
                if(String.join("",row).isEmpty())continue;
                if(++rows>501)throw new IllegalArgumentException("Import up to 500 items");
                if(rows==1)csv.append(String.join(",",row)).append("\n");
                else Catalog.row(csv,(Object[])row);
            }
        }
        return csv.toString();
    }
}
