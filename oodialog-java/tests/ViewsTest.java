package org.alchemy.oodialog;
import javax.swing.*;
import java.util.ArrayList;
import java.util.List;
import static org.alchemy.oodialog.RendererTest.*;

public final class ViewsTest {
    static final String FS="\u001f",RS="\u001e";
    static int checks;
    static void check(String got,String want){checks++;if(!got.equals(want))throw new AssertionError("expected ["+want+"], got ["+got+"]");}
    static void event(SwingRenderer r,String id,String type,String extra){check(r.pollEvent("10"),"1"+FS+"NOTIFY"+FS+id+FS+type+FS+extra);}
    static String o(SwingRenderer r,String id,String name,String...args){return op(r,"1",id,name,args);}
    static void sub(SwingRenderer r,String id,String...codes){for(String c:codes)check(act(r,"sub","1",id,c),"1");}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            check(""+act(r,"create",spec("1"),ctl("LISTVIEW","201","","REPORT SINGLESEL"),ctl("TREEVIEW","202","",""),ctl("TAB","203","","")).split(" ").length,"4");
            sub(r,"201","SEL","FOC","CHECK");
            check(o(r,"201","lv.insCol","-1","Name"+FS+"90"+FS+"left"),"0");
            check(o(r,"201","lv.insCol","-1","Value"+FS+"80"+FS+"right"),"1");
            check(o(r,"201","lv.colCount"),"2");
            check(o(r,"201","lv.colInfo","1"),"Value"+FS+"80"+FS+"right");
            check(o(r,"201","lv.insRow","-1","Alpha"+FS+"10","U"),"0 1");
            check(o(r,"201","lv.insRow","-1","Beta"+FS+"20","U"),"1 2");
            check(o(r,"201","lv.insRow","0","Zero"+FS+"0","U"),"0 3");
            check(o(r,"201","lv.uids"),"3 1 2");
            check(o(r,"201","lv.row","1"),"Alpha"+FS+"10");
            check(o(r,"201","lv.setCell","1","1","11"),"1");
            check(o(r,"201","lv.cell","1","1"),"11");
            check(msg(r,"201",0x1004,0,0),"3");
            check(o(r,"201","lv.find","be","-1","P"),"2");
            check(o(r,"201","lv.find","al","2","WP"),"1");
            check(""+(Views.natural("2","10")<0),"true");
            check(o(r,"201","lv.state","1","SELECT"),"1");
            event(r,"201","SEL","1"+FS+"SELECTED");
            check(o(r,"201","lv.state","2","SELECT"),"1");
            event(r,"201","SEL","1"+FS+"UNSELECTED");event(r,"201","SEL","2"+FS+"SELECTED");
            check(o(r,"201","lv.state","2","FOCUS"),"1");event(r,"201","FOC","2"+FS+"FOCUSED");
            check(o(r,"201","lv.itemState","2"),"SELECTED FOCUSED");
            check(o(r,"201","lv.next","-1","SELECTED"),"2");
            check(msg(r,"201",0x1032,0,0),"1");
            check(o(r,"201","lv.ex","ADD","CHECKBOXES GRIDLINES"),"1");
            check(o(r,"201","lv.ex","GET"),"CHECKBOXES GRIDLINES");
            check(o(r,"201","lv.check","2","1"),"1");event(r,"201","CHECK","2"+FS+"CHECKED");
            check(o(r,"201","lv.isChecked","2"),"1");
            check(o(r,"201","lv.order","2 3"),"1");
            check(o(r,"201","lv.uids"),"2 3 1");check(o(r,"201","lv.itemState","0"),"SELECTED FOCUSED");check(o(r,"201","lv.isChecked","0"),"1");
            check(o(r,"201","lv.del","1"),"1");check(o(r,"201","lv.uids"),"2 1");
            check(o(r,"201","lv.setCol","1",""+FS+"60"+FS+"center"),"1");
            check(msg(r,"201",0x101D,1,0),"60");
            check(o(r,"201","lv.delCol","1"),"1");check(o(r,"201","lv.row","0"),"Beta");
            check(o(r,"201","lv.clear"),"1");check(msg(r,"201",0x1004,0,0),"0");
            sub(r,"202","SELCHANGED","EXPANDING","EXPANDED");
            check(o(r,"202","tv.ins","0","LAST","Root"+FS+"BOLD"),"1");
            check(o(r,"202","tv.ins","1","LAST","Child B"+FS),"2");
            check(o(r,"202","tv.ins","1","FIRST","Child A"+FS),"3");
            check(o(r,"202","tv.kids","1"),"3 2");
            check(o(r,"202","tv.rel","3","PARENT"),"1");
            check(o(r,"202","tv.rel","1","CHILD"),"3");
            check(o(r,"202","tv.rel","3","NEXT"),"2");
            check(o(r,"202","tv.info","1"),"Root"+FS+"2"+FS+"BOLD");
            check(o(r,"202","tv.expand","1","EXPAND"),"1");
            event(r,"202","EXPANDING","1"+FS+"EXPANDED");event(r,"202","EXPANDED","1"+FS+"EXPANDED");
            check(o(r,"202","tv.rel","1","NEXTVISIBLE"),"3");
            check(o(r,"202","tv.select","3"),"1");
            event(r,"202","SELCHANGED","0"+FS+"3"+FS+"UNKNOWN");
            check(o(r,"202","tv.special","SELECTED"),"3");
            check(o(r,"202","tv.find","child b","0","0"),"2");
            check(o(r,"202","tv.modify","2","T"+FS+"Renamed"+FS),"1");
            check(o(r,"202","tv.text","2"),"Renamed");
            check(o(r,"202","tv.order","1","2 3"),"1");
            check(o(r,"202","tv.kids","1"),"2 3");
            check(msg(r,"202",0x1105,0,0),"3");
            check(o(r,"202","tv.del","1"),"1");check(msg(r,"202",0x1105,0,0),"0");check(o(r,"202","tv.special","SELECTED"),"0");
            check(o(r,"202","tv.ins","0","LAST","New"+FS),"4");
            sub(r,"203","SELCHANGING","SELCHANGE");
            check(o(r,"203","tab.ins","-1","&First"),"0");check(o(r,"203","tab.ins","-1","Second"),"1");
            check(msg(r,"203",0x1304,0,0),"2");check(msg(r,"203",0x130B,0,0),"0");
            check(msg(r,"203",0x130C,1,0),"0");check(r.pollEvent("0"),"");
            check(o(r,"203","tab.ins","0","Prepended"),"0");check(msg(r,"203",0x130B,0,0),"2");
            check(o(r,"203","tab.selectText","first"),"1");check(msg(r,"203",0x130B,0,0),"1");
            check(msg(r,"203",0x1330,2,0),"0");event(r,"203","SELCHANGING","");event(r,"203","SELCHANGE","");
            check(o(r,"203","tab.text","2"),"Second");
            check(o(r,"203","tab.setText","2","Changed"),"1");check(o(r,"203","tab.text","2"),"Changed");
            check(msg(r,"203",0x1308,2,0),"1");check(msg(r,"203",0x1304,0,0),"2");
            check(msg(r,"203",0x1309,0,0),"1");check(msg(r,"203",0x130B,0,0),"-1");
            String menu="0"+FS+"1"+FS+"&File"+FS+RS+"1"+FS+"101"+FS+"&Open\tCtrl+O"+FS+RS+"1"+FS+"102"+FS+"Disabled"+FS+"DISABLED";
            check(act(r,"setMenu","1",menu),"1");check(act(r,"setMenu","1",""),"1");
            check(r.pollEvent("0"),"");
        }
        // Exercise genuine widget listeners, rather than just renderer calls.
        SwingUtilities.invokeAndWait(()->{
            List<String> events=new ArrayList<>();
            Views.ListView lv=new Views.ListView("REPORT",(code,extra)->events.add(code+":"+extra),k->null);
            lv.op("insRow","-1","One","");lv.op("insRow","-1","Two","");
            ((JTable)lv.main()).setRowSelectionInterval(1,1);
            check(lv.op("itemState","1","",""),"SELECTED FOCUSED");
            check(String.join(",",events),"INSERTED:0,INSERTED:1,CHANGING:1,SEL:1"+FS+"SELECTED,FOC:1"+FS+"FOCUSED");
            Views.TreeView tv=new Views.TreeView("",(code,extra)->events.add(code+":"+extra),k->null);
            tv.op("ins","0","LAST","Root"+FS);events.clear();
            ((JTree)tv.main()).setSelectionRow(0);
            check(tv.op("special","SELECTED","",""),"1");
            check(String.join(",",events),"SELCHANGING:0"+FS+"1"+FS+"UNKNOWN,SELCHANGED:0"+FS+"1"+FS+"UNKNOWN");
            Views.Tabs tabs=new Views.Tabs("",(code,extra)->events.add(code),k->null);
            tabs.op("ins","-1","A","");tabs.op("ins","-1","B","");events.clear();
            ((JTabbedPane)tabs.main()).setSelectedIndex(1);
            check(String.join(",",events),"SELCHANGING,SELCHANGE");
            events.clear();
            String menu="0"+FS+"1"+FS+"&File"+FS+RS+"1"+FS+"101"+FS+"&Open\tCtrl+O"+FS+RS+"1"+FS+"102"+FS+"Disabled"+FS+"DISABLED";
            JMenuBar bar=Menus.bar(menu,events::add);
            check(bar.getMenu(0).getText(),"File");
            check(bar.getMenu(0).getItem(0).getText(),"Open");
            check(""+bar.getMenu(0).getItem(1).isEnabled(),"false");
            bar.getMenu(0).getItem(1).doClick(0);bar.getMenu(0).getItem(0).doClick(0);
            check(String.join(",",events),"101");
            // Incremental row/model updates preserve both selection and ordering.
            Views.ListView many=new Views.ListView("REPORT",(code,extra)->{},k->null);
            many.op("insRow","-1","First","");
            many.op("state","0","SELECT","");
            for(int k=0;k<1500;k++)many.op("insRow","-1","Row "+k,"");
            check(many.msg(0x1004,0,0),"1501");check(many.msg(0x1032,0,0),"1");
            many.op("insRow","0","Inserted","");
            check(many.op("itemState","1","",""),"SELECTED");
            many.op("del","0","","");check(many.op("itemState","0","",""),"SELECTED");
            check(""+((JTable)many.main()).isRowSelected(0),"true");
            Views.TreeView manyNodes=new Views.TreeView("",(code,extra)->{},k->null);
            manyNodes.op("ins","0","LAST","Root"+FS+"EXPANDED");
            for(int k=0;k<1000;k++)manyNodes.op("ins","1","LAST","Node "+k+FS);
            check(manyNodes.msg(0x1105,0,0),"1001");
            check(""+((JTree)manyNodes.main()).getRowCount(),"1001");
        });
        System.out.println("PASS "+checks+" view/menu assertions");
    }
}
