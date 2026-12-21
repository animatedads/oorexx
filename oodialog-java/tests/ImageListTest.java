package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.tree.*;
import java.awt.*;
import java.awt.image.BufferedImage;
import java.util.*;
import java.io.*;
import static org.alchemy.oodialog.RendererTest.*;

public final class ImageListTest {
    static int checks;
    static void same(Object got,Object expected){checks++;if(!Objects.equals(got,expected))throw new AssertionError("expected "+expected+" got "+got);}
    static String wire(String mask){return "[[\"strip\",0,0,2,2"+mask+"],[\"strip\",2,0,2,2]]";}
    static String o(SwingRenderer r,String id,String name,String...args){return op(r,"1",id,name,args);}
    static int pixel(Icon icon,int x,int y){BufferedImage p=new BufferedImage(icon.getIconWidth(),icon.getIconHeight(),BufferedImage.TYPE_INT_ARGB);Graphics g=p.getGraphics();icon.paintIcon(new JLabel(),g,0,0);g.dispose();return p.getRGB(x,y);}
    public static void main(String[] args)throws Exception{
        BufferedImage strip=new BufferedImage(4,2,BufferedImage.TYPE_INT_ARGB);
        strip.setRGB(0,0,0xffff00ff);strip.setRGB(1,0,0xff123456);strip.setRGB(2,0,0xffabcdef);
        ByteArrayOutputStream png=new ByteArrayOutputStream();javax.imageio.ImageIO.write(strip,"png",png);
        String data="data:image/png;base64,"+Base64.getEncoder().encodeToString(png.toByteArray());
        SwingUtilities.invokeAndWait(()->{
            RasterIcons icons=new RasterIcons(k->k.equals("strip")?strip:null);
            icons.set(wire(",\"255,0,255\""),"SMALL");
            same(pixel(icons.get(0,"NORMAL"),0,0),0);
            same(pixel(icons.get(0,"NORMAL"),1,0),0xff123456);
            same(pixel(icons.get(1,"SMALL"),0,0),0xffabcdef);
            same(icons.get(0,"STATE"),null);
            same(icons.get(-1,"SMALL"),null);
            icons.set("[[\"strip\",3,0,2,2]]","NORMAL");same(icons.get(0,"NORMAL"),null);
            icons.set("","NORMAL");same(pixel(icons.get(0,"NORMAL"),1,0),0xff123456);
        });
        try(SwingRenderer r=new SwingRenderer(true)){
            act(r,"create",spec("1"),ctl("LISTVIEW","201","","REPORT"),ctl("TREEVIEW","202","",""),ctl("TAB","203","",""),ctl("BUTTON","204","Press",""),ctl("LISTVIEW","205","","ICON"));
            same(act(r,"image","strip",data),"1");
            for(String id:new String[]{"201","202","203","204","205"})same(o(r,id,"icons",wire(",\"255,0,255\""),"NORMAL"),"1");
            same(o(r,"201","icons",wire(""),"STATE"),"1");
            same(o(r,"201","lv.insCol","-1","Title\u001f100\u001fleft"),"0");
            same(o(r,"201","lv.insRow","-1","Alpha","U"),"0 1");
            same(o(r,"201","lv.insRow","-1","Beta","U"),"1 2");
            same(o(r,"201","lv.icon","0","0"),"1");
            same(o(r,"201","lv.getIcon","0"),"0");
            same(o(r,"201","lv.simg","0","2"),"1");same(o(r,"201","lv.simg","0"),"2");
            same(o(r,"201","lv.state","0","SELECT"),"1");
            SwingUtilities.invokeAndWait(()->{
                JTable t=(JTable)r.componentForTest("1","201");JLabel l=(JLabel)t.prepareRenderer(t.getCellRenderer(0,0),0,0);
                same(l.getIcon().getIconWidth(),8);
                same(pixel(l.getIcon(),0,0),0xffabcdef);
                same(pixel(l.getIcon(),7,0),0xff123456);
                same(r.componentForTest("1","205") instanceof JList,true);
            });
            for(String mode:new String[]{"ICON","SMALLICON","LIST","REPORT"}){
                same(o(r,"201","lv.view",mode),"1");same(o(r,"201","lv.view"),mode);same(o(r,"201","lv.itemState","0"),"SELECTED");
                SwingUtilities.invokeAndWait(()->{
                    JComponent component=r.componentForTest("1","201");
                    if(mode.equals("REPORT"))same(((JTable)component).isRowSelected(0),true);
                    else{
                        JList<?> l=(JList<?>)component;same(l.isSelectedIndex(0),true);
                        same(l.getLayoutOrientation(),mode.equals("LIST")?JList.VERTICAL_WRAP:JList.HORIZONTAL_WRAP);
                        l.setSize(300,180);l.doLayout();
                        same(l.getCellBounds(0,0).contains(l.indexToLocation(0)),true);
                    }
                });
            }
            same(o(r,"201","lv.view","LIST"),"1");same(o(r,"201","lv.order","2 1"),"1");
            same(o(r,"201","lv.getIcon","1"),"0");same(o(r,"201","lv.itemState","1"),"SELECTED");
            same(o(r,"202","tv.ins","0","LAST","Root"),"1");same(o(r,"202","tv.icon","1","0 1"),"1");
            same(o(r,"202","icons",wire(""),"STATE"),"1");same(o(r,"202","tv.state","1","1"),"1");
            SwingUtilities.invokeAndWait(()->{
                JTree t=(JTree)r.componentForTest("1","202");Object node=t.getPathForRow(0).getLastPathComponent();
                JLabel l=(JLabel)t.getCellRenderer().getTreeCellRendererComponent(t,node,false,false,true,0,false);
                same(pixel(l.getIcon(),7,0),0xff123456);
                l=(JLabel)t.getCellRenderer().getTreeCellRendererComponent(t,node,true,false,true,0,true);
                same(pixel(l.getIcon(),6,0),0xffabcdef);
            });
            same(o(r,"203","tab.ins","-1","One"),"0");same(o(r,"203","tab.icon","0","1"),"1");
            same(o(r,"203","tab.ins","0","Before"),"0");
            SwingUtilities.invokeAndWait(()->{
                JTabbedPane t=(JTabbedPane)r.componentForTest("1","203");same(t.getIconAt(0),null);same(pixel(t.getIconAt(1),0,0),0xffabcdef);
                JButton b=(JButton)r.componentForTest("1","204");same(pixel(b.getIcon(),1,0),0xff123456);same(pixel(b.getRolloverIcon(),0,0),0xffabcdef);
            });
            same(o(r,"204","ilAlign","TOP","1 2 3 4"),"1");
            SwingUtilities.invokeAndWait(()->{JButton b=(JButton)r.componentForTest("1","204");same(b.getVerticalTextPosition(),SwingConstants.BOTTOM);same(b.getIcon().getIconWidth(),6);same(b.getIcon().getIconHeight(),8);});
            same(o(r,"204","icons","","NORMAL"),"1");
            SwingUtilities.invokeAndWait(()->same(((JButton)r.componentForTest("1","204")).getIcon(),null));
            same(o(r,"203","icons","","NORMAL"),"1");
            SwingUtilities.invokeAndWait(()->same(((JTabbedPane)r.componentForTest("1","203")).getIconAt(1),null));
        }
        System.out.println("PASS "+checks+" raster image-list and layout assertions");
    }
}
