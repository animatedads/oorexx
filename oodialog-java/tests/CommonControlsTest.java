package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.time.*;
import java.util.*;
import static org.alchemy.oodialog.RendererTest.*;

public final class CommonControlsTest {
    static final String FS="\u001f";
    static int count;
    static void same(String a,String b){count++;if(!Objects.equals(a,b))throw new AssertionError("expected ["+b+"] got ["+a+"]");}
    static void check(boolean b,String msg){count++;if(!b)throw new AssertionError(msg);}
    static String ctl(String kind,String id,String opts,String x,String y,String w,String h){return rec("kind",kind,"id",id,"x",x,"y",y,"cx",w,"cy",h,"text","","opts",opts);}
    static String call(SwingRenderer r,String id,String name,String... a){return op(r,"1",id,name,a);}
    static String message(SwingRenderer r,String id,int m,int w,int l){return act(r,"msg","1",id,Integer.toString(m),Integer.toString(w),Integer.toString(l));}
    static String button(int id,String text,String style,String state){return String.join(FS,""+id,text,style,state,"-1");}
    static String event(String... a){return String.join(FS,a);}
    static void click(Component parent,String text){
        for(Component c:((Container)parent).getComponents())if(c instanceof AbstractButton b&&b.getText().equals(text)){b.doClick(0);return;}throw new AssertionError("button not found "+text);
    }
    public static void main(String[] args)throws Exception{
        java.awt.image.BufferedImage strip=new java.awt.image.BufferedImage(8,4,java.awt.image.BufferedImage.TYPE_INT_ARGB);
        strip.setRGB(4,0,0xff123456);java.io.ByteArrayOutputStream png=new java.io.ByteArrayOutputStream();javax.imageio.ImageIO.write(strip,"png",png);
        String data="data:image/png;base64,"+Base64.getEncoder().encodeToString(png.toByteArray());
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctl("TOOLBAR","100","","0","0","0","0"),ctl("STATUSBAR","101","","0","0","0","0"),
                    ctl("EDIT","102","","5","25","60","14"),ctl("UPDOWN","103","AUTOBUDDY BUDDYINT RIGHT WRAP","0","0","12","14"),
                    ctl("MONTHCALENDAR","104","DAYSTATE","5","45","110","100"),ctl("DATETIMEPICKER","105","SHOWNONE","120","45","85","14"));
                JComponent panel=r.componentForTest("1","0"),tb=r.componentForTest("1","100"),sb=r.componentForTest("1","101");
                same(""+tb.getWidth(),""+panel.getWidth());same(""+tb.getY(),"0");same(""+(sb.getY()+sb.getHeight()),""+panel.getHeight());
                same(call(r,"100","tb.insert","-1",button(301,"First","BUTTON","ENABLED")),"1");
                same(call(r,"100","tb.insert","-1",button(302,"Last","BUTTON","")),"1");
                same(call(r,"100","tb.insert","1",button(303,"Bold","CHECK","ENABLED")),"1");
                same(act(r,"image","strip",data),"1");same(call(r,"100","icons","[[\"strip\",0,0,4,4],[\"strip\",4,0,4,4]]","NORMAL"),"1");
                same(call(r,"100","tb.setImage","301","1"),"1");ImageIcon icon=(ImageIcon)((AbstractButton)tb.getComponent(0)).getIcon();same(""+icon.getIconWidth(),"4");
                same(Integer.toHexString(((java.awt.image.BufferedImage)icon.getImage()).getRGB(0,0)),"ff123456");
                same(call(r,"100","tb.setImage","301","-1"),"1");
                same(call(r,"100","tb.count"),"3");same(call(r,"100","tb.indexOf","303"),"1");same(call(r,"100","tb.indexOf","999"),"-1");
                same(call(r,"100","tb.get","1"),button(303,"Bold","CHECK","ENABLED"));
                same(call(r,"100","tb.has","302","ENABLED"),"0");
                same(call(r,"100","tb.setState","302","ENABLED","1"),"1");same(call(r,"100","tb.has","302","ENABLED"),"1");
                same(call(r,"100","tb.setText","301","New"),"1");same(call(r,"100","tb.byCmd","301"),button(301,"New","BUTTON","ENABLED"));
                click(tb,"Bold");same(call(r,"100","tb.has","303","CHECKED"),"1");click(tb,"Bold");same(call(r,"100","tb.has","303","CHECKED"),"0");
                same(call(r,"100","tb.insert","-1",button(304,"Left","CHECKGROUP","ENABLED CHECKED")),"1");
                same(call(r,"100","tb.insert","-1",button(305,"Right","CHECKGROUP","ENABLED")),"1");
                click(tb,"Right");same(call(r,"100","tb.has","304","CHECKED"),"0");same(call(r,"100","tb.has","305","CHECKED"),"1");
                same(call(r,"100","tb.setState","302","HIDDEN","1"),"1");same(""+tb.getComponentCount(),"4");
                same(call(r,"101","sb.parts"),"-1");same(call(r,"101","sb.setText","0","Ready"),"1");same(call(r,"101","getText"),"Ready");
                same(call(r,"101","sb.setParts","80 160 -1"),"1");same(call(r,"101","sb.parts"),"80 160 -1");same(call(r,"101","sb.text","0"),"Ready");
                same(call(r,"101","sb.setText","1","Middle"),"1");same(call(r,"101","sb.text","1"),"Middle");same(call(r,"101","sb.setText","3","bad"),"0");
                same(call(r,"101","sb.setTip","1","Tip!"),"1");same(call(r,"101","sb.tip","1"),"Tip!");
                String[] box=call(r,"101","sb.rect","1").split(" ");same(box[0],"80");same(box[2],"160");
                same(call(r,"101","sb.simple","1"),"1");same(call(r,"101","sb.setText","255","one"),"1");same(call(r,"101","sb.text","255"),"one");same(call(r,"101","sb.rect","1"),"");
                same(call(r,"101","sb.simple","0"),"1");same(call(r,"101","sb.text","1"),"Middle");
                same(call(r,"101","sb.bk","#ffff00"),"");same(call(r,"101","sb.bk",""),"#ffff00");
                same(call(r,"101","sb.minHeight","30"),"1");same(""+sb.getHeight(),"30");
                same(call(r,"103","ud.buddy"),"102");same(message(r,"103",0x46f,0,10),"0");same(call(r,"103","ud.range"),"0 10");
                same(message(r,"103",0x471,0,9),"0");same(call(r,"102","getText"),"9");same(call(r,"103","ud.accel","0 3;2 5"),"1");
                same(act(r,"sub","1","103","DELTAPOS"),"1");
                CommonControls.UpDown ud=(CommonControls.UpDown)r.componentForTest("1","103");click(ud,"▴");same(message(r,"103",0x472,0,0),"0");same(call(r,"102","getText"),"0");
                ud.adjust(1,2500);same(message(r,"103",0x472,0,0),"5");same(call(r,"102","getText"),"5");
                same(call(r,"104","mc.set","2024-02-15T00:00:00"),"1");same(call(r,"104","mc.get"),"2024-02-15T00:00:00");
                same(call(r,"104","mc.months",""),"2024-02-01T00:00:00"+FS+"2024-02-29T00:00:00"+FS+"1");
                same(call(r,"104","mc.firstDay","0"),"0");same(call(r,"104","mc.months","P"),"2024-01-29T00:00:00"+FS+"2024-03-10T00:00:00"+FS+"3");
                same(call(r,"104","mc.today","2024-02-20T00:00:00"),"2024-02-20T00:00:00");
                same(call(r,"104","mc.range","2024-02-10T00:00:00","2024-02-25T00:00:00"),"1");same(call(r,"104","mc.getRange"),"2024-02-10T00:00:00"+FS+"2024-02-25T00:00:00");
                same(call(r,"104","mc.dayStateFrom","2024-02-01T00:00:00","16384"),"1");
                CommonControls.Month month=(CommonControls.Month)r.componentForTest("1","104");int i=(int)java.time.temporal.ChronoUnit.DAYS.between(month.first(),LocalDate.of(2024,2,15));
                check(month.cells[i].getFont().isBold(),"bold mask");check(!month.cells[0].isEnabled(),"range disabled");
                String[] cell=call(r,"104","mc.grid","CELL",i/7+" "+i%7).split(FS,-1);same(cell[1],"2024-02-15T00:00:00");same(cell[4],"1");
                int[] q=Arrays.stream(cell[0].split(" ")).mapToInt(Integer::parseInt).toArray();same(call(r,"104","mc.hit",""+((q[0]+q[2])/2),""+((q[1]+q[3])/2)),"DATE 2024-02-15T00:00:00");
                same(act(r,"sub","1","104","SELCHANGE"),"1");same(act(r,"sub","1","104","SELECT"),"1");month.cells[i+1].doClick(0);same(call(r,"104","mc.get"),"2024-02-16T00:00:00");
                same(call(r,"105","dtp.set","2024-02-29T13:14:15"),"1");same(call(r,"105","dtp.get"),"2024-02-29T13:14:15");
                same(call(r,"105","dtp.format","dddd, MMMM d, yyyy HH:mm:ss"),"1");
                CommonControls.DateTime dt=(CommonControls.DateTime)r.componentForTest("1","105");
                same(dt.shownText(),"Thursday, February 29, 2024 13:14:15");           // dev28: the text shown, whichever Swing class shows it (REQ-00018001)
                same(call(r,"105","dtp.range","2024-01-01T00:00:00","2024-12-31T23:59:59"),"1");
                same(call(r,"105","dtp.set","2025-01-01T00:00:00"),"1");same(call(r,"105","dtp.get"),"2024-12-31T23:59:59");
                same(call(r,"105","dtp.none"),"1");same(call(r,"105","dtp.valid"),"0");
                same(act(r,"sub","1","105","DATETIMECHANGE"),"1");same(call(r,"105","dtp.setUser","2024-02-29T07:00:00"),"1");same(call(r,"105","dtp.valid"),"1");
                dt.check.doClick(0);same(call(r,"105","dtp.valid"),"0");
                same(call(r,"0","size","400","300"),"1");same(""+tb.getWidth(),"400");same(""+(sb.getY()+sb.getHeight()),"300");
            });
            same(r.pollEvent("0"),event("1","CMD","303","0",""));same(r.pollEvent("0"),event("1","CMD","303","0",""));same(r.pollEvent("0"),event("1","CMD","305","0",""));
            same(r.pollEvent("0"),event("1","NOTIFY","103","DELTAPOS","9"+FS+"-9"));same(r.pollEvent("0"),event("1","NOTIFY","103","DELTAPOS","0"+FS+"5"));
            same(r.pollEvent("0"),event("1","NOTIFY","104","SELCHANGE","2024-02-16T00:00:00"+FS+"2024-02-16T00:00:00"));same(r.pollEvent("0"),event("1","NOTIFY","104","SELECT","2024-02-16T00:00:00"+FS+"2024-02-16T00:00:00"));
            same(r.pollEvent("0"),event("1","NOTIFY","105","DATETIMECHANGE","2024-02-29T07:00:00"+FS+"1"));same(r.pollEvent("0"),event("1","NOTIFY","105","DATETIMECHANGE","2024-02-29T07:00:00"+FS+"0"));same(r.pollEvent("0"),"");
            // A real Swing timer advances a pressed up-down button without
            // requiring/relying on a physical mouse in the headless witness.
            SwingUtilities.invokeAndWait(()->{
                same(message(r,"103",0x46f,0,100),"0");
                same(message(r,"103",0x471,0,0),"5");
                same(call(r,"103","ud.accel","0 2"),"1");
                CommonControls.UpDown ud=(CommonControls.UpDown)r.componentForTest("1","103");
                AbstractButton up=(AbstractButton)ud.getComponent(0);up.getModel().setArmed(true);up.getModel().setPressed(true);
            });
            long deadline=System.nanoTime()+2_000_000_000L;
            while(System.nanoTime()<deadline&&message(r,"103",0x472,0,0).equals("0"))Thread.sleep(40);
            check(Integer.parseInt(message(r,"103",0x472,0,0))>=2,"hold timer stepped");
            SwingUtilities.invokeAndWait(()->{
                CommonControls.UpDown ud=(CommonControls.UpDown)r.componentForTest("1","103");
                AbstractButton up=(AbstractButton)ud.getComponent(0);int before=ud.pos;up.getModel().setPressed(false);up.getModel().setArmed(false);same(""+ud.pos,""+before);
            });
            int after=Integer.parseInt(message(r,"103",0x472,0,0));Thread.sleep(180);same(message(r,"103",0x472,0,0),""+after);
            same(act(r,"destroy","1"),"1");same(r.pollEvent("0"),"");
        }
        System.out.println("PASS "+count+" common-control assertions");
    }
}
