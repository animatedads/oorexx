package org.alchemy.oodialog;
import javax.swing.*;
import javax.swing.text.JTextComponent;
import java.awt.*;
import java.awt.event.*;
import java.awt.image.BufferedImage;
import static org.alchemy.oodialog.RendererTest.*;

public final class EditorBandTipTest {
    static int count;
    static String FS="\u001f";
    static void same(String a,String b){count++;if(!a.equals(b))throw new AssertionError("expected ["+b+"] got ["+a+"]");}
    static void yes(boolean b,String why){count++;if(!b)throw new AssertionError(why);}
    static String ctl(String kind,String id,String opts,String x,String y,String w,String h){return rec("kind",kind,"id",id,"x",x,"y",y,"cx",w,"cy",h,"text","","opts",opts);}
    static String op1(SwingRenderer r,String id,String name,String... args){return op(r,"1",id,name,args);}
    static String band(int id,String text,String style,int child,int cx){return "{\"id\":"+id+",\"text\":"+Rebar.quote(text)+",\"style\":"+Rebar.quote(style)+",\"child\":"+child+",\"cx\":"+cx+"}";}
    static String event(String... args){return String.join(FS,args);}
    static Point origin(Component c){Point p=new Point();for(Component k=c;k!=null;k=k.getParent())p.translate(k.getX(),k.getY());return p;}
    static MouseEvent mouse(Component c,int id,int x,int y){Point p=origin(c);return new MouseEvent(c,id,123,0,x,y,p.x+x,p.y+y,0,false,0);}
    public static void main(String[] args)throws Exception{
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),
                    ctl("EDIT","11","MULTILINE WANTRETURN","11","31","1","1"),ctl("BUTTON","10","OWNER NOTAB","10","30","110","40"),
                    ctl("SCROLLBAR","12","VERTICAL","120","30","9","40"),ctl("REBAR","20","","0","0","0","0"),
                    ctl("TOOLBAR","21","","0","0","0","0"),ctl("COMBO","22","","4","4","35","12"),
                    ctl("EDIT","23","","4","4","35","12"),ctl("BUTTON","1","DEFAULT","130","70","35","12"),
                    ctl("TAB","30","","135","30","55","35"));
                act(r,"show","1","NORMAL");
                JComponent root=r.componentForTest("1","0"),surface=r.componentForTest("1","10"),proxy=r.componentForTest("1","11");
                yes(!surface.isFocusable(),"NOTAB owner drawn surface");yes(proxy.isFocusable(),"focusable text proxy");
                same(op1(r,"11","setText","line1\r\nline2"),"1");
                same(act(r,"msg","1","11","177","0","-1"),"1");yes(((JTextComponent)proxy).getSelectedText().contains("line2"),"select all in actual proxy");
                same(op1(r,"11","replaceSel","hello"),"1");same(op1(r,"11","getText"),"hello");
                act(r,"sub","1","0","KEY");
                yes(!r.routeKey(new KeyEvent(proxy,KeyEvent.KEY_PRESSED,123,0,KeyEvent.VK_ENTER,KeyEvent.CHAR_UNDEFINED)),"WANTRETURN not eaten by dialog");
                String style=event("#000000","1","NULL","#ffffff","10pt \"Courier New\", sans-serif","#000000","T","","LEFT");
                String[] one=op1(r,"10","gdi","extent","MMMMMMMMMM",style).split(" "),two=op1(r,"10","gdi","extent","iiiiiiiiii",style).split(" ");
                same(one[0],two[0]);
                same(op1(r,"10","gdi","ownerDraw","",""),"1");
                same(op1(r,"10","gdi","fillRect",event("0","0","50","20"),style),"1");
                String shown=act(r,"gdiShow");yes(Integer.parseInt(shown)>=1,"owner paint published");
                BufferedImage img=r.snapshotForTest("1");same(Integer.toHexString(img.getRGB(surface.getX()+5,surface.getY()+5)&0xffffff),"ffffff");
                same(op1(r,"12","sb.range","0","100"),"1");same(op1(r,"12","sb.pos","20"),"1");same(op1(r,"12","sb.getRange"),"0 100");
                JScrollBar bar=(JScrollBar)r.componentForTest("1","12");bar.setValueIsAdjusting(true);bar.setValue(35);
                same(op1(r,"12","sb.getPos"),"20");bar.setValueIsAdjusting(false);same(""+bar.getValue(),"20");
                same(op1(r,"12","sb.pos","35"),"1");same(""+bar.getValue(),"35");
                same(op1(r,"21","tb.insert","-1",event("301","New","BUTTON","ENABLED","-1")),"1");
                same(op1(r,"20","rb.insert","-1",band(501,"Tools","CHILDEDGE",21,0)),"1");
                same(op1(r,"20","rb.insert","-1",band(502,"Pick \"a\"","NOGRIPPER",22,140)),"1");
                same(op1(r,"20","rb.insert","-1",band(503,"Address","BREAK",23,0)),"1");
                same(op1(r,"20","rb.count"),"3");same(op1(r,"20","rb.rows"),"2");same(op1(r,"20","rb.indexOf","502"),"1");
                yes(op1(r,"20","rb.get","1").contains("Pick \\\"a\\\""),"escaped band title");
                String[] a=op1(r,"20","rb.rect","0").split(" "),b=op1(r,"20","rb.rect","1").split(" "),c=op1(r,"20","rb.rect","2").split(" ");
                same(a[2],b[0]);same(""+(Integer.parseInt(b[2])-Integer.parseInt(b[0])),"140");yes(Integer.parseInt(c[1])>=Integer.parseInt(a[3]),"second row");
                JComponent toolbar=r.componentForTest("1","21");yes(SwingUtilities.isDescendingFrom(toolbar,r.componentForTest("1","20")),"toolbar parent is rebar");
                same(op1(r,"20","rb.insert","-1",band(504,"duplicate","",21,0)),"0");
                same(op1(r,"20","rb.move","0","1"),"1");same(op1(r,"20","rb.indexOf","501"),"1");
                same(op1(r,"20","rb.set","0","{\"cx\":180,\"text\":\"Choose\"}"),"1");
                same(op1(r,"20","rb.show","2","0"),"1");same(op1(r,"20","rb.rect","2"),"");same(op1(r,"20","rb.rows"),"1");
                same(op1(r,"20","rb.show","2","1"),"1");same(op1(r,"20","rb.rows"),"2");same(op1(r,"20","rb.del","2"),"1");
                yes(r.componentForTest("1","23").getParent()==root&&!r.componentForTest("1","23").isVisible(),"removed child hidden and returned to dialog");
                same(op1(r,"30","tab.ins","0","Settings"),"0");String[] page=op1(r,"30","tab.rect").split(" ");
                act(r,"create",rec("key","2","parent","1","px",page[0],"py",page[1],"cx","25","cy","12","title","Page","fontName","Dialog","fontSize","8"),ctl("EDIT","31","","0","0","20","10"));
                act(r,"show","2","NORMAL");JComponent child=r.componentForTest("2","0");
                Component outer=child;while(outer.getParent()!=root&&outer.getParent()!=null)outer=outer.getParent();yes(outer.getParent()==root&&root.getComponentZOrder(outer)==0,"embedded page is stacked above tab");
                JComponent edit=r.componentForTest("2","31");yes(r.routeKey(new KeyEvent(edit,KeyEvent.KEY_PRESSED,123,0,KeyEvent.VK_ENTER,KeyEvent.CHAR_UNDEFINED)),"parent default command");
                act(r,"destroy","2");
                same(op1(r,"900","tip.add","{\"key\":\"button\",\"host\":1,\"rect\":null,\"text\":\"Close \\\"now\\\"\"}"),"1");
                same(op1(r,"900","tip.count"),"1");same(op1(r,"900","tip.events","SHOW POP"),"1");same(op1(r,"900","tip.delay","0"),"1");
                same(op1(r,"900","tip.title","Title"),"1");same(op1(r,"900","tip.maxWidth","100"),"-1");
                String[] measure=op1(r,"900","tip.measure","a test").split(" ");yes(Integer.parseInt(measure[0])>0&&Integer.parseInt(measure[1])>0,"tooltip measure");
                r.routeMouse(mouse(r.componentForTest("1","1"),MouseEvent.MOUSE_MOVED,2,2));
            });
            same(r.pollEvent("0"),event("1","KEY","13","","11"));
            same(r.pollEvent("0"),event("1","SB","12","5","35"));same(r.pollEvent("0"),event("1","SB","12","4","35"));same(r.pollEvent("0"),event("1","SB","12","8","0"));
            same(r.pollEvent("0"),event("1","CMD","1","0",""));
            same(r.pollEvent("1000"),event("1","TT","900","SHOW","button"));same(op1(r,"900","tip.shown"),"button"+FS+"TitleClose \"now\"");
            same(op1(r,"900","tip.active","0"),"1");same(r.pollEvent("1000"),event("1","TT","900","POP","button"));
            SwingUtilities.invokeAndWait(()->{
                same(op1(r,"900","tip.active","1"),"1");same(op1(r,"900","tip.text","button",FS),"1");
                r.routeMouse(mouse(r.componentForTest("1","1"),MouseEvent.MOUSE_MOVED,2,2));
            });
            same(r.pollEvent("1000"),event("1","TT","900","NEEDTEXT","button"));
            same(op1(r,"900","tip.show","Dynamic"),"1");same(r.pollEvent("0"),event("1","TT","900","SHOW","button"));same(op1(r,"900","tip.shown"),"button"+FS+"TitleDynamic");
            SwingUtilities.invokeAndWait(()->{
                same(act(r,"addControl","1",ctl("LISTVIEW","40","REPORT","5","75","65","25")),"1");
                same(op1(r,"40","lv.insCol","-1",event("Name","90","left")),"0");
                same(op1(r,"40","lv.insRow","-1","Alpha","U"),"0 1");
                same(act(r,"sub","1","40","GETINFOTIP"),"1");
                same(op1(r,"60040","tip.tree","40"),"1");same(op1(r,"60040","tip.delay","0"),"1");
                JTable table=(JTable)r.componentForTest("1","40");table.setSize(100,50);r.routeMouse(mouse(table,MouseEvent.MOUSE_MOVED,10,5));
            });
            same(r.pollEvent("1000"),event("1","TT","900","POP","button"));
            same(r.pollEvent("1000"),event("1","NOTIFY","40","GETINFOTIP","0"));
            same(op1(r,"60040","tip.show","Row content"),"1");yes(op1(r,"60040","tip.shown").endsWith(FS+"Row content"),"item tip answer");
            same(act(r,"destroy","1"),"1");same(r.pollEvent("0"),"");
        }
        System.out.println("PASS "+count+" editor/rebar/tooltip assertions");
    }
}
