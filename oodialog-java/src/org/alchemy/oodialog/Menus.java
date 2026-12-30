/*
 * ooDialog Java menus. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.event.PopupMenuEvent;
import javax.swing.event.PopupMenuListener;
import java.awt.*;
import java.awt.event.KeyEvent;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.function.Consumer;

/** The renderer's depth-first FS/RS menu records map to Swing menu components. */
final class Menus {
    static final String FS="\u001f",RS="\u001e";
    record Entry(String id,String title,String flags,List<Entry> children){}
    static List<Entry> parse(String data){
        List<Entry> roots=new ArrayList<>();
        List<List<Entry>> stack=new ArrayList<>();stack.add(roots);
        for(String record:data.split(RS,-1)){
            if(record.isEmpty())continue;
            String[] q=record.split(FS,-1);
            if(q.length!=4)throw new IllegalArgumentException("menu record: expected 4 fields");
            int depth=Integer.parseInt(q[0]);if(depth<0||depth>=stack.size())throw new IllegalArgumentException("menu record depth "+depth);
            while(stack.size()>depth+1)stack.remove(stack.size()-1);
            Entry e=new Entry(q[1],q[2],q[3],new ArrayList<>());
            stack.get(depth).add(e);stack.add(e.children());
        }
        return roots;
    }
    static boolean flag(Entry e,String flag){return Views.has(e.flags(),flag);}
    static JMenuBar bar(String data,Consumer<String> pick){
        JMenuBar bar=new JMenuBar();
        for(Entry e:parse(data))if(!flag(e,"SEPARATOR"))bar.add(item(e,pick));
        return bar;
    }
    static JPopupMenu popup(String data,Consumer<String> pick){
        JPopupMenu pop=new JPopupMenu();
        // Menu selection/cancellation has exactly one result. Swing can hide
        // a popup before firing the chosen item's ActionEvent; defer cancel.
        boolean[] done={false};
        Consumer<String> finish=id->{if(!done[0]){done[0]=true;pick.accept(id);}};
        for(Entry e:parse(data)){if(flag(e,"SEPARATOR"))pop.addSeparator();else pop.add(item(e,finish));}
        pop.addPopupMenuListener(new PopupMenuListener(){
            public void popupMenuWillBecomeVisible(PopupMenuEvent e){}
            public void popupMenuWillBecomeInvisible(PopupMenuEvent e){SwingUtilities.invokeLater(()->finish.accept("0"));}
            public void popupMenuCanceled(PopupMenuEvent e){SwingUtilities.invokeLater(()->finish.accept("0"));}
        });
        return pop;
    }
    static JMenuItem item(Entry e,Consumer<String> pick){
        JMenuItem item;
        if(!e.children().isEmpty()){
            JMenu menu=new JMenu();for(Entry child:e.children()){if(flag(child,"SEPARATOR"))menu.addSeparator();else menu.add(item(child,pick));}item=menu;
        }else {
            if(flag(e,"RADIO"))item=new JRadioButtonMenuItem("",flag(e,"CHECKED"));
            else if(flag(e,"CHECKED")||flag(e,"CHECK"))item=new JCheckBoxMenuItem("",flag(e,"CHECKED"));
            else item=new JMenuItem();
            item.addActionListener(event->pick.accept(e.id()));
        }
        String[] split=e.title().split("\t",2);
        StringBuilder text=new StringBuilder();int mnemonic=-1,mnemonicIndex=-1;
        for(int i=0;i<split[0].length();i++){
            char c=split[0].charAt(i);
            if(c=='&'&&i+1<split[0].length()){
                c=split[0].charAt(++i);
                if(c!='&'&&mnemonic<0){mnemonic=KeyEvent.getExtendedKeyCodeForChar(c);mnemonicIndex=text.length();}
            }
            text.append(c);
        }
        item.setText(text.toString());if(mnemonic>0){item.setMnemonic(mnemonic);item.setDisplayedMnemonicIndex(mnemonicIndex);}
        item.setEnabled(!flag(e,"GRAYED")&&!flag(e,"DISABLED"));
        // Accelerators in the renderer protocol are display strings, e.g. Ctrl+O.
        if(!(item instanceof JMenu)&&split.length>1){
            String key=split[1].toUpperCase(Locale.ROOT).replace("CTRL+","ctrl ").replace("SHIFT+","shift ").replace("ALT+","alt ");
            KeyStroke ks=KeyStroke.getKeyStroke(key);if(ks!=null)item.setAccelerator(ks);
        }
        return item;
    }
    private Menus(){}
}
