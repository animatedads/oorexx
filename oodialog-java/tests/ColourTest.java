package org.alchemy.oodialog;

import javax.swing.*;
import java.awt.*;
import java.util.Objects;
import static org.alchemy.oodialog.RendererTest.*;

public final class ColourTest {
    static int checks;
    static void same(Object got,Object want){checks++;if(!Objects.equals(got,want))throw new AssertionError("expected "+want+" got "+got);}
    static String paint(SwingRenderer r,String id,String bg,String fg){return op(r,"1",id,"color",bg,fg);}
    static int pixel(SwingRenderer r,int x,int y){return r.snapshotForTest("1").getRGB(x,y)&0xffffff;}
    public static void main(String[] args)throws Exception{
        String image=BackdropTest.data(0xff1357bd,0xff1357bd,0xff1357bd,0xff1357bd);
        try(SwingRenderer r=new SwingRenderer(true)){
            SwingUtilities.invokeAndWait(()->{
                act(r,"create",spec("1"),ctl("STATIC","10","",""),ctl("EDIT","11","text",""),ctl("LIST","12","","MULTI"),
                    ctl("COMBO","13","","DROPDOWN"),ctl("GROUP","14","Group",""),ctl("EDIT","15","","MULTILINE"));
                JComponent root=r.componentForTest("1","0");root.setSize(480,260);
                // Exact arguments in the real rexxj/BSF Christmas failure.
                same(paint(r,"0","rgb(0,64,0)",""),"1");same(root.getBackground(),new Color(0,64,0));same(pixel(r,470,250),0x004000);
                same(paint(r,"0","#f0f0f0",""),"1");same(pixel(r,470,250),0xf0f0f0);
                JComponent label=r.componentForTest("1","10");
                op(r,"1","10","move","20","20");op(r,"1","10","size","50","25");
                same(paint(r,"10","rgb(0,64,0)","rgb(255,255,0)"),"1");
                same(label.getBackground(),new Color(0,64,0));same(label.getForeground(),Color.YELLOW);same(pixel(r,24,24),0x004000);
                same(paint(r,"10","","#ffffff"),"1");same(label.getBackground(),new Color(0,64,0));same(label.getForeground(),Color.WHITE);
                same(paint(r,"10","#00ff00",""),"1");same(label.getForeground(),Color.WHITE);same(pixel(r,24,24),0x00ff00);
                same(paint(r,"10","#abc","rgb( 1, 2, 3 )"),"1");same(label.getBackground(),new Color(0xaabbcc));same(label.getForeground(),new Color(1,2,3));
                // Invalid foreground cannot partially apply the new background.
                boolean refused=false;try{paint(r,"10","#000000","invalid");}catch(IllegalArgumentException ex){refused=true;}
                same(refused,true);same(label.getBackground(),new Color(0xaabbcc));same(label.getForeground(),new Color(1,2,3));
                JComponent edit=r.componentForTest("1","11");
                same(paint(r,"11","rgb(10,20,30)","#ffff00"),"1");same(edit.getBackground(),new Color(10,20,30));same(edit.getForeground(),Color.YELLOW);
                same(op(r,"1","11","getText"),"text");
                for(String id:new String[]{"12","15"}){
                    JComponent c=r.componentForTest("1",id);JScrollPane pane=(JScrollPane)c.getParent().getParent();
                    same(paint(r,id,"rgb(30,40,50)","rgb(200,210,220)"),"1");same(c.getBackground(),new Color(30,40,50));
                    same(c.getForeground(),new Color(200,210,220));same(pane.getViewport().getBackground(),new Color(30,40,50));
                }
                JComboBox<?> combo=(JComboBox<?>)r.componentForTest("1","13");
                same(paint(r,"13","#008000","rgb(255,255,255)"),"1");same(combo.getEditor().getEditorComponent().getBackground(),new Color(0x008000));same(combo.getEditor().getEditorComponent().getForeground(),Color.WHITE);
                JComponent group=r.componentForTest("1","14");
                same(paint(r,"14","","rgb(0,255,0)"),"1");
                same(((javax.swing.border.TitledBorder)group.getBorder()).getTitleColor(),Color.GREEN);
                same(act(r,"image","tile",image),"1");same(op(r,"1","10","backdrop","tile","TILE"),"1");
                same(paint(r,"10","rgb(40,50,60)","#ffffff"),"1");same(label.isOpaque(),false);same(pixel(r,24,24),0x1357bd);
            });
            same(r.pollEvent("0"),"");
        }
        System.out.println("PASS "+checks+" RGB and palette control colour assertions");
    }
}
