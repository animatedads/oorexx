/*
 * ooDialog Java view controls. Architecture: Tom Dyer, Alchemy project.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * Common Public License v1.0 (LICENSE).
 */
package org.alchemy.oodialog;

import javax.swing.*;
import javax.swing.event.*;
import javax.swing.table.*;
import javax.swing.tree.*;
import java.awt.*;
import java.awt.event.*;
import java.util.*;
import java.util.List;
import java.awt.image.BufferedImage;
import java.util.function.Function;

/** Swing implementations of the existing lv.*, tv.*, tab.* renderer operations.
 * All access is on the renderer's EDT. No interpreter callback runs there.
 */
final class Views {
    static final String SEP = "\u001f";
    interface Notice { void send(String code, String extra); }
    interface View {
        JComponent main();
        JComponent component();
        String op(String name, String a, String b, String c);
        String msg(int message, int w, int l);
        default void dispose(){}
    }
    static View create(String kind, String opts, Notice notice, Function<String,BufferedImage> images) {
        return switch(kind) {
            case "LISTVIEW" -> new ListView(opts, notice, images);
            case "TREEVIEW" -> new TreeView(opts, notice, images);
            case "TAB" -> new Tabs(opts, notice, images);
            default -> throw missing(kind);
        };
    }
    static UnsupportedOperationException missing(String s) { return new UnsupportedOperationException("ooDialog Java renderer: "+s); }
    static int n(String x) { return x.isEmpty()?0:Integer.parseInt(x); }
    static String s(long x) { return Long.toString(x); }
    static String yes(boolean x) { return x?"1":"0"; }
    static boolean has(String a,String b) { return Arrays.asList(a.toUpperCase(Locale.ROOT).split("\\s+")).contains(b); }
    static boolean valid(int i,int length) { return i>=0 && i<length; }
    static int insertAt(int i,int length) {return i<0||i>length?length:i;}
    static String[] fields(String a) { return a.split(SEP,-1); }
    static String at(String[] fields,int i) { return i<fields.length?fields[i]:""; }
    static String rect(Rectangle r) {return r==null?"":r.x+" "+r.y+" "+(r.x+r.width)+" "+(r.y+r.height);}
    static String plain(String t){return t.replace("&&","\u0000").replace("&","").replace("\u0000","&");}
    static String keys(InputEvent e) {
        List<String> flags=new ArrayList<>();
        if(e.isShiftDown())flags.add("SHIFT");if(e.isControlDown())flags.add("CONTROL");if(e.isAltDown())flags.add("ALT");
        return flags.isEmpty()?"NONE":String.join(" ",flags);
    }
    /** Numeric runs compare by value, without overflowing a Java integer. */
    static int natural(String a,String b){
        int i=0,j=0;
        while(i<a.length()&&j<b.length()){
            char x=a.charAt(i),y=b.charAt(j);
            if(x>='0'&&x<='9'&&y>='0'&&y<='9'){
                int end=i,other=j;while(end<a.length()&&a.charAt(end)>='0'&&a.charAt(end)<='9')end++;
                while(other<b.length()&&b.charAt(other)>='0'&&b.charAt(other)<='9')other++;
                int start=i,begin=j;while(start<end&&a.charAt(start)=='0')start++;while(begin<other&&b.charAt(begin)=='0')begin++;
                int cmp=Integer.compare(end-start,other-begin);if(cmp!=0)return cmp;
                cmp=a.substring(start,end).compareTo(b.substring(begin,other));if(cmp!=0)return cmp;
                i=end;j=other;
            }else{int cmp=Character.compare(Character.toLowerCase(x),Character.toLowerCase(y));if(cmp!=0)return cmp;i++;j++;}
        }
        return Integer.compare(a.length()-i,b.length()-j);
    }
    static final class Row {
        final int uid;
        final List<String> cells;
        boolean selected, checked;
        int icon=-1,simg;
        List<ViewInteraction.Paint> paint=List.of();
        Row(int uid,String[] cells){this.uid=uid;this.cells=new ArrayList<>(Arrays.asList(cells));}
        String cell(int c){return valid(c,cells.size())?cells.get(c):"";}
        void set(int c,String value){if(c<0)throw new IllegalArgumentException("negative column");while(cells.size()<=c)cells.add("");cells.set(c,value);}
    }
    static final class Col {
        String text, align;
        int width;
        Col(String text,int width,String align){this.text=text;this.width=width;this.align=align.isEmpty()?"left":align;}
    }
    static final class KeyEx {
        String shift="l",control="l",alt="l";
        static String lock(int vk){try{return Toolkit.getDefaultToolkit().getLockingKeyState(vk)?"On":"Off";}catch(UnsupportedOperationException|IllegalArgumentException ex){return "Off";}}
        String value(KeyEvent e){
            String side=e.getKeyLocation()==KeyEvent.KEY_LOCATION_RIGHT?"r":"l";
            switch(e.getKeyCode()){case KeyEvent.VK_SHIFT:shift=side;break;case KeyEvent.VK_CONTROL:control=side;break;case KeyEvent.VK_ALT,KeyEvent.VK_ALT_GRAPH:alt=side;break;}
            String info="num"+lock(KeyEvent.VK_NUM_LOCK)+" caps"+lock(KeyEvent.VK_CAPS_LOCK);
            if(e.isShiftDown())info+=" "+shift+"Shift";if(e.isControlDown())info+=" "+control+"Control";if(e.isAltDown())info+=" "+alt+"Alt";
            return s(SwingRenderer.virtualKey(e.getKeyCode()))+SEP+(e.isShiftDown()?1:0)+" "+(e.isControlDown()?1:0)+" "+(e.isAltDown()?1:0)+SEP+info+" scroll"+lock(KeyEvent.VK_SCROLL_LOCK);
        }
    }
    static void scrollBy(JScrollPane pane,int x,int y){
        JViewport v=pane.getViewport();Point p=v.getViewPosition();Dimension extent=v.getExtentSize(),size=v.getViewSize();
        p.x=Math.max(0,Math.min(Math.max(0,size.width-extent.width),p.x+x));p.y=Math.max(0,Math.min(Math.max(0,size.height-extent.height),p.y+y));v.setViewPosition(p);
    }
    static final class ListView implements View {
        final List<Row> rows=new ArrayList<>();
        final List<Col> cols=new ArrayList<>();
        final Set<String> extended=new LinkedHashSet<>();
        final JTable table;
        final JList<Row> list;
        final RasterIcons icons;
        final RowModel listModel=new RowModel();
        final class RowModel extends AbstractListModel<Row>{
            public int getSize(){return rows.size();}public Row getElementAt(int i){return rows.get(i);}
            void add(int i){fireIntervalAdded(this,i,i);}void del(int i){fireIntervalRemoved(this,i,i);}
            void changed(){fireContentsChanged(this,0,Math.max(0,rows.size()-1));}
        }
        final JScrollPane scroll;
        final Notice note;
        final boolean single,editLabels;
        final ViewInteraction.Editor editor;
        final ViewInteraction.Draw draw;
        final ViewInteraction.Scroll scrolling;
        Row pressedSelected;boolean painted;
        int uid,hoverTime=-1;final KeyEx keyEx=new KeyEx();
        Row focus;
        boolean mute;
        String view;
        final AbstractTableModel model=new AbstractTableModel() {
            public int getRowCount(){return rows.size();}
            public int getColumnCount(){return Math.max(1,cols.size());}
            public String getColumnName(int i){return valid(i,cols.size())?cols.get(i).text:"";}
            public Object getValueAt(int r,int c){return rows.get(r).cell(c);}
        };
        ListView(String opts,Notice note,Function<String,BufferedImage> images){
            this.icons=new RasterIcons(images);this.note=note;single=has(opts,"SINGLESEL");editLabels=has(opts,"EDIT");editor=new ViewInteraction.Editor(note);
            view=has(opts,"REPORT")?"REPORT":has(opts,"SMALLICON")?"SMALLICON":has(opts,"LIST")?"LIST":"ICON";
            table=new JTable(model){
                @Override protected void processMouseEvent(MouseEvent e){
                    int r=rowAtPoint(e.getPoint()),c=columnAtPoint(e.getPoint());
                    if(e.getID()==MouseEvent.MOUSE_PRESSED)pressedSelected=r>=0&&rows.get(r).selected&&rows.get(r)==focus?rows.get(r):null;
                    if(r>=0&&c==0&&extended.contains("CHECKBOXES")&&SwingUtilities.isLeftMouseButton(e)&&e.getX()-getCellRect(r,c,true).x<stateWidth()){
                        if(e.getID()==MouseEvent.MOUSE_CLICKED)setCheck(r,!rows.get(r).checked);
                        return; // a state image click is not a row selection
                    }
                    super.processMouseEvent(e);
                }
            };
            table.setAutoResizeMode(JTable.AUTO_RESIZE_OFF);
            table.setSelectionMode(single?ListSelectionModel.SINGLE_SELECTION:ListSelectionModel.MULTIPLE_INTERVAL_SELECTION);
            table.getTableHeader().setReorderingAllowed(false);
            table.setDefaultRenderer(Object.class,(t,value,selected,foc,r,c)->{
                JLabel label=new JLabel(Objects.toString(value,""));
                label.setOpaque(true);label.setForeground(selected?t.getSelectionForeground():t.getForeground());
                label.setBackground(selected?t.getSelectionBackground():t.getBackground());
                label.setFont(t.getFont());
                String align=valid(c,cols.size())?cols.get(c).align:"left";
                label.setHorizontalAlignment("right".equalsIgnoreCase(align)?SwingConstants.RIGHT:"center".equalsIgnoreCase(align)?SwingConstants.CENTER:SwingConstants.LEFT);
                ViewInteraction.paint(label,rows.get(r).paint,c);
                if(c==0)return itemLabel(label,rows.get(r),false);
                return label;
            });
            list=new JList<>(listModel){
                @Override protected void processMouseEvent(MouseEvent e){
                    int i=hitList(e.getPoint());
                    if(e.getID()==MouseEvent.MOUSE_PRESSED)pressedSelected=i>=0&&rows.get(i).selected&&rows.get(i)==focus?rows.get(i):null;
                    if(i>=0&&extended.contains("CHECKBOXES")&&SwingUtilities.isLeftMouseButton(e)){
                        Rectangle bounds=getCellBounds(i,i);
                        if(e.getX()-bounds.x<stateWidth()&&(!view.equals("ICON")||e.getY()-bounds.y<stateWidth())){
                            if(e.getID()==MouseEvent.MOUSE_CLICKED)setCheck(i,!rows.get(i).checked);
                            return;
                        }
                    }
                    super.processMouseEvent(e);
                }
            };
            list.setSelectionMode(table.getSelectionModel().getSelectionMode());
            list.setCellRenderer((l,r,i,selected,focus)->{
                JLabel label=new JLabel(r.cell(0));label.setOpaque(true);label.setFont(l.getFont());
                label.setForeground(selected?l.getSelectionForeground():l.getForeground());label.setBackground(selected?l.getSelectionBackground():l.getBackground());
                label.setBorder(BorderFactory.createEmptyBorder(2,4,2,4));
                ViewInteraction.paint(label,r.paint,0);return itemLabel(label,r,view.equals("ICON"));
            });
            scroll=new JScrollPane(table);
            draw=new ViewInteraction.Draw(note,this::visibleRows);
            scrolling=new ViewInteraction.Scroll(scroll,note);
            draw.observe(scroll.getViewport());
            new ViewInteraction.Drag(table,scroll,note,table::rowAtPoint,editor);
            new ViewInteraction.Drag(list,scroll,note,this::hitList,editor);
            list.addListSelectionListener(e->{
                if(mute||view.equals("REPORT")||e.getValueIsAdjusting())return;
                for(int i=0;i<rows.size();i++)setSelection(i,list.isSelectedIndex(i));
                int lead=list.getLeadSelectionIndex();if(valid(lead,rows.size()))setFocus(rows.get(lead));
            });
            list.addMouseListener(new MouseAdapter(){public void mouseClicked(MouseEvent e){
                int i=hitList(e.getPoint());if(i<0)return;String detail=i+SEP+0+SEP+keys(e);
                if(SwingUtilities.isRightMouseButton(e))note.send("RCLICK",detail);
                else if(SwingUtilities.isLeftMouseButton(e)){note.send("CLICK",detail);if(e.getClickCount()==2){editor.stopDelay();note.send("DBLCLK",detail);note.send("ACTIVATE",s(i));}else maybeEdit(e,rows.get(i));}
            }});
            list.addKeyListener(new KeyAdapter(){public void keyPressed(KeyEvent e){key(e);}});
            table.getSelectionModel().addListSelectionListener(e->{
                if(mute||!view.equals("REPORT")||e.getValueIsAdjusting())return;
                for(int i=0;i<rows.size();i++)setSelection(i,table.isRowSelected(i));
                int lead=table.getSelectionModel().getLeadSelectionIndex();
                if(valid(lead,rows.size()))setFocus(rows.get(lead));
            });
            table.addMouseListener(new MouseAdapter(){public void mouseClicked(MouseEvent e){
                int r=table.rowAtPoint(e.getPoint()), c=table.columnAtPoint(e.getPoint());
                if(r>=0){
                    String detail=r+SEP+c+SEP+keys(e);
                    if(SwingUtilities.isRightMouseButton(e))note.send("RCLICK",detail);
                    else if(SwingUtilities.isLeftMouseButton(e)){note.send("CLICK",detail);if(e.getClickCount()==2){editor.stopDelay();note.send("DBLCLK",detail);note.send("ACTIVATE",s(r));}else if(c==0)maybeEdit(e,rows.get(r));}
                }
            }});
            table.getTableHeader().addMouseListener(new MouseAdapter(){public void mouseClicked(MouseEvent e){
                int i=table.columnAtPoint(e.getPoint());if(i>=0)note.send("COLUMNCLICK",s(i));
            }});
            table.addKeyListener(new KeyAdapter(){public void keyPressed(KeyEvent e){
                key(e);
            }});
            layoutMode(view);refresh(true);
        }
        void key(KeyEvent e){if(e.getKeyCode()==KeyEvent.VK_F2&&editLabels&&focus!=null){begin(focus);e.consume();}if(e.getKeyCode()==KeyEvent.VK_ENTER&&focus!=null){note.send("ACTIVATE",s(rows.indexOf(focus)));e.consume();}note.send("KEYDOWN",s(SwingRenderer.virtualKey(e.getKeyCode())));note.send("KEYDOWNEX",keyEx.value(e));}
        void maybeEdit(MouseEvent e,Row row){if(editLabels&&pressedSelected==row&&!e.isShiftDown()&&!e.isControlDown())editor.later(()->{if(rows.contains(row)&&row.selected)begin(row);});}
        Rectangle itemBounds(int i){return !valid(i,rows.size())?null:view.equals("REPORT")?table.getCellRect(i,0,true):list.getCellBounds(i,i);}
        Rectangle labelBounds(Row row){
            Rectangle r=itemBounds(rows.indexOf(row));if(r==null)return null;
            Icon pic=icons.get(row.icon,view.equals("ICON")?"NORMAL":"SMALL");
            if(view.equals("ICON")){int h=pic==null?0:pic.getIconHeight()+4;r.y+=h;r.height=Math.max(18,r.height-h);}
            else{int offset=pic==null?0:pic.getIconWidth()+4;if(extended.contains("CHECKBOXES"))offset+=stateWidth();else if(row.simg>0)offset+=icons.width("STATE")+4;r.x+=offset;r.width=Math.max(1,r.width-offset);}
            return r;
        }
        boolean begin(Row row){return rows.contains(row)&&editor.begin(main(),()->rows.indexOf(row),row.cell(0),()->labelBounds(row));}
        String visibleRows(){
            Rectangle r=scroll.getViewport().getViewRect();if(rows.isEmpty()||r.width<=0||r.height<=0)return "";
            int first=-1,last=-1;
            if(view.equals("REPORT")){
                first=table.rowAtPoint(new Point(0,r.y));if(first<0)return "";
                last=table.rowAtPoint(new Point(0,r.y+r.height-1));if(last<0)last=rows.size()-1;
            }else{
                // Wrapped cells can be visible in multiple columns; the wire asks for the enclosing index interval.
                for(int i=0;i<rows.size();i++){Rectangle cell=list.getCellBounds(i,i);if(cell!=null&&cell.intersects(r)){if(first<0)first=i;last=i;}}
            }
            return first<0?"":first+" "+last;
        }
        void paint(String data){
            Map<Integer,List<ViewInteraction.Paint>> parsed=new HashMap<>();
            for(Object raw:(List<?>)ResizeRules.Json.read(data)){
                List<?> q=(List<?>)raw;List<ViewInteraction.Paint> p=new ArrayList<>();
                for(Object cell:(List<?>)q.get(1)){List<?> f=(List<?>)cell;p.add(ViewInteraction.Paint.parse((Integer)f.get(0),f,1));}
                parsed.put((Integer)q.get(0),List.copyOf(p));
            }
            for(Row r:rows)if(parsed.containsKey(r.uid))r.paint=parsed.get(r.uid);if(!parsed.isEmpty())painted=true;
            dimensions();table.repaint();list.repaint();draw.answer();
        }
        public void dispose(){editor.dispose();draw.dispose();scrolling.dispose();}
        int stateWidth(){return Math.max(20,icons.width("STATE")+8);}
        int hitList(Point p){int i=list.locationToIndex(p);Rectangle bounds=i<0?null:list.getCellBounds(i,i);return bounds!=null&&bounds.contains(p)?i:-1;}
        Component itemLabel(JLabel label,Row row,boolean large){
            Icon pic=icons.get(row.icon,large?"NORMAL":"SMALL"), state=icons.get(extended.contains("CHECKBOXES")?(row.checked?1:0):row.simg-1,"STATE");
            label.setIcon(large?pic:RasterIcons.join(state,pic));
            if(large){label.setHorizontalAlignment(SwingConstants.CENTER);label.setVerticalTextPosition(SwingConstants.BOTTOM);label.setHorizontalTextPosition(SwingConstants.CENTER);}
            if(extended.contains("CHECKBOXES")&&state==null||large&&state!=null){
                JPanel panel=new JPanel(new BorderLayout());panel.setOpaque(true);panel.setBackground(label.getBackground());
                JComponent mark;
                if(state!=null){JLabel l=new JLabel(state);l.setVerticalAlignment(SwingConstants.TOP);mark=l;}
                else{JCheckBox check=new JCheckBox("",row.checked);check.setOpaque(false);check.setEnabled(main().isEnabled());mark=check;}
                panel.add(mark,BorderLayout.WEST);panel.add(label,BorderLayout.CENTER);return panel;
            }
            return label;
        }
        void layoutMode(String mode){
            JComponent old=main();boolean focused=old.isFocusOwner();if(!view.equals(mode))editor.end(true,false);view=mode;JComponent now=main();
            if(old!=now){now.setFont(old.getFont());now.setForeground(old.getForeground());now.setBackground(old.getBackground());now.setEnabled(old.isEnabled());}
            list.setLayoutOrientation(mode.equals("LIST")?JList.VERTICAL_WRAP:JList.HORIZONTAL_WRAP);
            list.setVisibleRowCount(0);scroll.setViewportView(now);if(focused)now.requestFocusInWindow();
            scroll.setHorizontalScrollBarPolicy(ScrollPaneConstants.HORIZONTAL_SCROLLBAR_AS_NEEDED);
            scroll.setVerticalScrollBarPolicy(mode.equals("LIST")?ScrollPaneConstants.VERTICAL_SCROLLBAR_NEVER:ScrollPaneConstants.VERTICAL_SCROLLBAR_AS_NEEDED);
        }
        void dimensions(){
            int font=table.getFontMetrics(table.getFont()).getHeight();
            int base=Math.max(font+4,Math.max(icons.height("SMALL"),icons.height("STATE"))+4);
            if(table.getRowHeight()!=base)table.setRowHeight(base);
            int maxFont=font;
            if(painted)for(int i=0;i<rows.size();i++){int h=font;for(ViewInteraction.Paint p:rows.get(i).paint)if(p.font()!=null)h=Math.max(h,table.getFontMetrics(p.font()).getHeight());maxFont=Math.max(maxFont,h);if(table.getRowHeight(i)!=Math.max(base,h+4))table.setRowHeight(i,Math.max(base,h+4));}
            if(view.equals("REPORT"))return;
            font=maxFont;boolean large=view.equals("ICON");String type=large?"NORMAL":"SMALL";
            int textWidth=80;FontMetrics fm=list.getFontMetrics(list.getFont());for(Row row:rows)textWidth=Math.max(textWidth,fm.stringWidth(row.cell(0))+12);
            list.setFixedCellWidth(large?Math.max(96,Math.max(textWidth,icons.width(type)+12)+stateWidth()):Math.max(100,textWidth+icons.width(type)+stateWidth()));
            list.setFixedCellHeight(large?Math.max(font+icons.height(type)+12,icons.height("STATE")+8):Math.max(font+8,Math.max(icons.height(type),icons.height("STATE"))+8));
        }
        public JComponent main(){return view.equals("REPORT")?table:list;}
        public JComponent component(){return scroll;}
        void setSelection(int i,boolean selected){Row r=rows.get(i);if(r.selected!=selected){note.send("CHANGING",s(i));r.selected=selected;note.send("SEL",i+SEP+(selected?"SELECTED":"UNSELECTED"));draw.request();}}
        void setFocus(Row row){if(focus==row)return;int old=rows.indexOf(focus);if(old>=0)note.send("FOC",old+SEP+"UNFOCUSED");focus=row;int i=rows.indexOf(row);if(i>=0)note.send("FOC",i+SEP+"FOCUSED");}
        void setCheck(int i,boolean checked){Row r=rows.get(i);if(r.checked!=checked){r.checked=checked;note.send("CHECK",i+SEP+(checked?"CHECKED":"UNCHECKED"));table.repaint();list.repaint();draw.request();}}
        void refresh(boolean columns){
            mute=true;
            try {
                if(columns){
                    model.fireTableStructureChanged();
                    for(int i=0;i<cols.size();i++){
                        TableColumn col=table.getColumnModel().getColumn(i);Col c=cols.get(i);
                        col.setPreferredWidth(width(i));col.setWidth(width(i));
                        DefaultTableCellRenderer header=new DefaultTableCellRenderer();
                        header.setHorizontalAlignment(c.align.equalsIgnoreCase("right")?SwingConstants.RIGHT:c.align.equalsIgnoreCase("center")?SwingConstants.CENTER:SwingConstants.LEFT);
                        col.setHeaderRenderer(header);
                    }
                }else model.fireTableDataChanged();
                listModel.changed();table.clearSelection();list.clearSelection();
                for(int i=0;i<rows.size();i++)if(rows.get(i).selected){table.addRowSelectionInterval(i,i);list.addSelectionInterval(i,i);}
                dimensions();
                table.setShowGrid(extended.contains("GRIDLINES"));
                scroll.setColumnHeaderView(view.equals("REPORT")?table.getTableHeader():null);
                table.repaint();list.repaint();
            }finally{mute=false;}
            editor.reposition();draw.request();
        }
        int width(int i){
            Col c=cols.get(i);if(c.width>=0)return Math.max(1,c.width);
            FontMetrics fm=table.getFontMetrics(table.getFont());int px=1;
            for(Row r:rows)px=Math.max(px,fm.stringWidth(r.cell(i))+12);
            if(c.width==-2)px=Math.max(px,fm.stringWidth(c.text)+12);
            return px;
        }
        int next(int start,String flags){
            int step=has(flags,"PREV")?-1:1;
            for(int i=start+step;valid(i,rows.size());i+=step)
                if((!has(flags,"SELECTED")||rows.get(i).selected)&&(!has(flags,"FOCUSED")||rows.get(i)==focus))return i;
            return -1;
        }
        public String op(String name,String a,String b,String z){
            int i;try{i=n(a);}catch(NumberFormatException e){i=-1;}
            Row row=valid(i,rows.size())?rows.get(i):null;
            Col col=valid(i,cols.size())?cols.get(i):null;
            switch(name){
                case "insCol":{String[] q=fields(b);int j=insertAt(i,cols.size());cols.add(j,new Col(at(q,0),n(at(q,1)),at(q,2)));
                    for(Row r:rows)if(r.cells.size()>j)r.cells.add(j,"");refresh(true);return s(j);}
                case "delCol":if(col==null)return "0";cols.remove(i);for(Row r:rows)if(valid(i,r.cells.size()))r.cells.remove(i);refresh(true);return "1";
                case "colCount":return s(cols.size());
                case "colInfo":return col==null?"":col.text+SEP+col.width+SEP+col.align;
                case "setColWidth":if(col==null)return "0";col.width=n(b);refresh(true);return "1";
                case "setCol":if(col==null)return "0";String[] q=fields(b);if(!at(q,0).isEmpty()||at(q,3).equals("1"))col.text=at(q,0);if(!at(q,1).isEmpty())col.width=n(q[1]);if(!at(q,2).isEmpty())col.align=q[2];refresh(true);return "1";
                case "insRow":{int j=insertAt(i,rows.size());Row r=new Row(++uid,fields(b));rows.add(j,r);
                    mute=true;try{model.fireTableRowsInserted(j,j);listModel.add(j);dimensions();}finally{mute=false;}note.send("INSERTED",s(j));editor.reposition();draw.request();return z.equals("U")?j+" "+r.uid:s(j);}
                case "count":return s(rows.size());
                case "cell":return row==null?"":row.cell(n(b));
                case "setCell":if(row==null)return "0";row.set(n(b),z);model.fireTableCellUpdated(i,n(b));listModel.changed();dimensions();editor.reposition();draw.request();return "1";
                case "row":return row==null?"":String.join(SEP,row.cells);
                case "uid":return row==null?"0":s(row.uid);
                case "uids":return String.join(" ",rows.stream().map(r->s(r.uid)).toList());
                case "order":{Map<Integer,Row> by=new LinkedHashMap<>();for(Row r:rows)by.put(r.uid,r);List<Row> ordered=new ArrayList<>();
                    for(String token:a.split(" +"))if(!token.isEmpty()){Row r=by.remove(n(token));if(r!=null)ordered.add(r);}ordered.addAll(by.values());rows.clear();rows.addAll(ordered);refresh(false);return "1";}
                case "del":if(row==null)return "0";note.send("DELETE",s(i));rows.remove(i);if(focus==row)focus=null;
                    mute=true;try{model.fireTableRowsDeleted(i,i);listModel.del(i);dimensions();}finally{mute=false;}editor.reposition();draw.request();return "1";
                case "clear":note.send("DELETEALL","");rows.clear();focus=null;refresh(false);return "1";
                case "cd.on":draw.enable();return "1";
                case "cd.paint":paint(a);return "1";
                case "editCancel":editor.end(false,true);return "1";
                case "icons":icons.set(a,b);refresh(false);return "1";
                case "icon":if(row==null)return "0";row.icon=n(b);table.repaint();list.repaint();draw.request();return "1";
                case "getIcon":return row==null?"-1":s(row.icon);
                case "simg":if(row==null)return "0";if(b.isEmpty())return s(row.simg);row.simg=n(b);table.repaint();list.repaint();draw.request();return "1";
                case "state":if(row==null)return "0";if(b.equals("SELECT")){if(single)for(int j=0;j<rows.size();j++)if(j!=i)setSelection(j,false);setSelection(i,true);}else if(b.equals("DESELECT"))setSelection(i,false);else setFocus(row);refresh(false);return "1";
                case "itemState":return row==null?"":String.join(" ",row.selected?"SELECTED":"",row==focus?"FOCUSED":"").trim();
                case "deselAll":for(int j=0;j<rows.size();j++)setSelection(j,false);refresh(false);return "1";
                case "next":return s(next(i,b));
                case "check":for(int j=0;j<rows.size();j++)if(i<0||i==j)setCheck(j,b.equals("1"));return "1";
                case "isChecked":return yes(row!=null&&row.checked);
                case "find":{int start=n(b),count=rows.size();String search=a.toLowerCase(Locale.ROOT);for(int k=1;k<=count;k++){int j=start+k;if(j>=count){if(!z.contains("W"))break;j%=count;}if(j<0)continue;String text=rows.get(j).cell(0).toLowerCase(Locale.ROOT);if(z.contains("P")?text.startsWith(search):text.equals(search))return s(j);}return "-1";}
                case "ex":if(a.equals("GET"))return String.join(" ",extended);for(String word:b.split(" +"))if(!word.isEmpty()){if(a.equals("ADD"))extended.add(word);else extended.remove(word);}refresh(false);return "1";
                case "view":if(a.isEmpty())return view;if(!Set.of("REPORT","ICON","SMALLICON","LIST").contains(a))throw missing("list view mode "+a);layoutMode(a);refresh(true);return "1";
                case "sort":{int column=i;Comparator<Row> cmp=Comparator.comparing(r->r.cell(column),Views::natural);rows.sort(b.equals("D")?cmp.reversed():cmp);focus=null;refresh(false);return "1";}
                case "rect":if(row==null)return "";if(!view.equals("REPORT")){Rectangle r=list.getCellBounds(i,i);return r==null?"":rect(SwingUtilities.convertRectangle(list,r,scroll));}int ci=b.isEmpty()?-1:n(b);if(ci>=table.getColumnCount())return "";Rectangle rr=table.getCellRect(i,Math.max(0,ci),true);if(ci<0)rr=rr.union(table.getCellRect(i,table.getColumnCount()-1,true));return rect(SwingUtilities.convertRectangle(table,rr,scroll));
                case "hit":if(!view.equals("REPORT"))return hitList(SwingUtilities.convertPoint(scroll,n(a),n(b),list))+" 0";Point p=SwingUtilities.convertPoint(scroll,n(a),n(b),table);int ri=table.rowAtPoint(p), cj=table.columnAtPoint(p);return ri<0?"-1 0":ri+" "+Math.max(0,cj);
                default:throw missing("lv."+name);
            }
        }
        public String msg(int n,int w,int l){return switch(n){
            case 0x1017,0x1076->{if(w==-1){editor.end(true,false);yield "0";}yield yes(valid(w,rows.size())&&begin(rows.get(w)));}
            case 0x102F,0x1027,0x102A,0x1015->"0"; // same inert messages as Wasm
            case 0x1047->{int old=hoverTime;hoverTime=l;yield s(old);}
            case 0x1048->s(hoverTime);
            case 0x1014->{scrollBy(scroll,w,l);yield "1";}
            case 0x1028->{int rh=view.equals("REPORT")?table.getRowHeight():list.getFixedCellHeight();yield s(Math.max(1,scroll.getViewport().getExtentSize().height/Math.max(1,rh>0?rh:20)));}
            case 0x1033->s(((w!=0?20:70)<<16)|(w!=0?80:75));
            case 0x1004->s(rows.size());
            case 0x1032->s(rows.stream().filter(r->r.selected).count());
            case 0x101D->valid(w,cols.size())?s(width(w)):"0";
            case 0x1013->{if(valid(w,rows.size())){if(view.equals("REPORT"))table.scrollRectToVisible(table.getCellRect(w,0,true));else list.ensureIndexIsVisible(w);}yield "1";}
            default->throw missing("list-view message "+n);
        };}
    }
    static final class Node extends DefaultMutableTreeNode {
        final int id;
        boolean open,bold;int img=-1,simg=-1,state;
        ViewInteraction.Paint paint;
        Node(int id,String text){super(text);this.id=id;}
        String text(){return Objects.toString(getUserObject(),"");}
        Node parent(){return (Node)getParent();}
        List<Node> kids(){List<Node> result=new ArrayList<>();for(int i=0;i<getChildCount();i++)result.add((Node)getChildAt(i));return result;}
        TreePath path(){return new TreePath(getPath());}
    }
    static final class TreeView implements View {
        final Node root=new Node(0,"");
        final Map<Integer,Node> nodes=new LinkedHashMap<>();
        final DefaultTreeModel model=new DefaultTreeModel(root);
        Node pressedSelected;
        final JTree tree=new JTree(model){
            @Override protected void processMouseEvent(MouseEvent e){if(e.getID()==MouseEvent.MOUSE_PRESSED){TreePath p=getPathForLocation(e.getX(),e.getY());pressedSelected=p!=null&&((Node)p.getLastPathComponent()).id==selected?(Node)p.getLastPathComponent():null;}super.processMouseEvent(e);}
        };
        final JScrollPane scroll=new JScrollPane(tree);
        final Notice note;
        int next,selected,drop,indent=19;final KeyEx keyEx=new KeyEx();
        boolean mute;
        final RasterIcons icons;
        final ViewInteraction.Editor editor;final ViewInteraction.Draw draw;final boolean editLabels;
        TreeView(String opts,Notice note,Function<String,BufferedImage> images){
            this.icons=new RasterIcons(images);this.note=note;root.open=true;editLabels=has(opts,"EDIT");editor=new ViewInteraction.Editor(note);draw=new ViewInteraction.Draw(note,this::visibleRows);
            draw.observe(scroll.getViewport());new ViewInteraction.Drag(tree,scroll,note,p->{TreePath path=tree.getPathForLocation(p.x,p.y);return path==null?-1:((Node)path.getLastPathComponent()).id;},editor);
            tree.setRowHeight(0);tree.setRootVisible(false);tree.setShowsRootHandles(true);
            tree.getSelectionModel().setSelectionMode(TreeSelectionModel.SINGLE_TREE_SELECTION);
            tree.setCellRenderer(new DefaultTreeCellRenderer(){
                public Component getTreeCellRendererComponent(JTree t,Object value,boolean sel,boolean exp,boolean leaf,int row,boolean focus){
                    super.getTreeCellRendererComponent(t,value,sel,exp,leaf,row,focus);
                    Node n=(Node)value;setText(n.text());setIcon(RasterIcons.join(n.state>0?icons.get(n.state,"STATE"):null,icons.get(sel&&n.simg>=0?n.simg:n.img,"NORMAL")));setFont(t.getFont().deriveFont(n.bold?Font.BOLD:Font.PLAIN));
                    setBackgroundSelectionColor(UIManager.getColor("Tree.selectionBackground"));
                    if(n.id==drop&&drop!=0)setBackgroundNonSelectionColor(new Color(210,230,255));else setBackgroundNonSelectionColor(t.getBackground());
                    if(n.paint!=null){if(n.paint.fg()!=null)setForeground(n.paint.fg());if(n.paint.bg()!=null){setBackgroundNonSelectionColor(n.paint.bg());setBackgroundSelectionColor(n.paint.bg());}if(n.paint.font()!=null)setFont(n.paint.font());}
                    return this;
                }
            });
            tree.addTreeSelectionListener(e->{
                if(mute)return;
                Node n=(Node)tree.getLastSelectedPathComponent();int id=n==null?0:n.id;
                if(id!=selected){
                    AWTEvent current=EventQueue.getCurrentEvent();
                    String action=current instanceof MouseEvent?"MOUSE":current instanceof KeyEvent?"KEYBOARD":"UNKNOWN";
                    selectNotice(id,action);
                }
            });
            tree.addTreeWillExpandListener(new TreeWillExpandListener(){
                public void treeWillExpand(TreeExpansionEvent e){if(!mute)note.send("EXPANDING",((Node)e.getPath().getLastPathComponent()).id+SEP+"EXPANDED");}
                public void treeWillCollapse(TreeExpansionEvent e){if(!mute)note.send("EXPANDING",((Node)e.getPath().getLastPathComponent()).id+SEP+"COLLAPSED");}
            });
            tree.addTreeExpansionListener(new TreeExpansionListener(){
                public void treeExpanded(TreeExpansionEvent e){change(e,true);}
                public void treeCollapsed(TreeExpansionEvent e){change(e,false);}
                private void change(TreeExpansionEvent e,boolean expanded){if(mute)return;Node n=(Node)e.getPath().getLastPathComponent();n.open=expanded;note.send("EXPANDED",n.id+SEP+(expanded?"EXPANDED":"COLLAPSED"));editor.reposition();draw.request();}
            });
            tree.addKeyListener(new KeyAdapter(){public void keyPressed(KeyEvent e){if(e.getKeyCode()==KeyEvent.VK_F2&&editLabels&&nodes.containsKey(selected)){begin(nodes.get(selected));e.consume();}note.send("KEYDOWN",s(SwingRenderer.virtualKey(e.getKeyCode())));note.send("KEYDOWNEX",keyEx.value(e));}});
            tree.addMouseListener(new MouseAdapter(){public void mouseClicked(MouseEvent e){
                TreePath path=tree.getPathForLocation(e.getX(),e.getY());if(path==null)return;
                Node n=(Node)path.getLastPathComponent();
                if(SwingUtilities.isRightMouseButton(e))note.send("RCLICK","");
                else if(e.getClickCount()==2){editor.stopDelay();note.send("DBLCLK","");}
                else{note.send("CLICK","");if(editLabels&&pressedSelected==n)editor.later(()->{if(nodes.containsKey(n.id)&&selected==n.id)begin(n);});}
            }});
        }
        Rectangle labelBounds(Node node){
            if(!nodes.containsKey(node.id))return null;Rectangle r=tree.getPathBounds(node.path());if(r==null)return null;
            Icon pic=RasterIcons.join(node.state>0?icons.get(node.state,"STATE"):null,icons.get(selected==node.id&&node.simg>=0?node.simg:node.img,"NORMAL"));
            if(pic!=null){r.x+=pic.getIconWidth()+4;r.width=Math.max(1,r.width-pic.getIconWidth()-4);}return r;
        }
        boolean begin(Node node){return editor.begin(tree,()->nodes.containsKey(node.id)?node.id:-1,node.text(),()->labelBounds(node));}
        String visibleRows(){
            Rectangle r=scroll.getViewport().getViewRect();if(r.width<=0||r.height<=0)return "";
            List<String> result=new ArrayList<>();int first=tree.getClosestRowForLocation(0,r.y);
            for(int i=Math.max(0,first);i<tree.getRowCount();i++){Rectangle b=tree.getRowBounds(i);if(b==null||b.y>=r.y+r.height)break;if(b.y+b.height<=r.y)continue;
                Node n=(Node)tree.getPathForRow(i).getLastPathComponent();result.add(n.id+":"+Math.max(0,n.getLevel()-1));}
            return String.join(" ",result);
        }
        void paint(String data){
            Map<Integer,ViewInteraction.Paint> parsed=new LinkedHashMap<>();
            for(Object raw:(List<?>)ResizeRules.Json.read(data)){List<?> q=(List<?>)raw;parsed.put((Integer)q.get(0),ViewInteraction.Paint.parse(-1,q,1));}
            for(var entry:parsed.entrySet()){Node n=nodes.get(entry.getKey());if(n!=null){n.paint=entry.getValue();model.nodeChanged(n);}}
            tree.repaint();editor.reposition();draw.answer();
        }
        public void dispose(){editor.dispose();draw.dispose();}
        public JComponent main(){return tree;}
        public JComponent component(){return scroll;}
        void selectNotice(int id,String action){if(id!=selected){int old=selected;note.send("SELCHANGING",old+SEP+id+SEP+action);selected=id;note.send("SELCHANGED",old+SEP+id+SEP+action);draw.request();}}
        void refresh(){
            mute=true;
            try{
                model.reload();tree.expandPath(root.path());
                for(Node n:walk(root,false))if(n.open&&ancestorsOpen(n))tree.expandPath(n.path());
                Node sel=nodes.get(selected);if(sel!=null&&ancestorsOpen(sel))tree.setSelectionPath(sel.path());else tree.clearSelection();
            }finally{mute=false;}
            editor.reposition();draw.request();
        }
        boolean ancestorsOpen(Node n){for(Node p=n.parent();p!=null;p=p.parent())if(!p.open)return false;return true;}
        List<Node> walk(Node n,boolean visible){List<Node> result=new ArrayList<>();for(Node child:n.kids()){result.add(child);if(!visible||child.open)result.addAll(walk(child,visible));}return result;}
        void openParents(Node n){for(Node p=n.parent();p!=null;p=p.parent())p.open=true;}
        int id(Node n){return n==null?0:n.id;}
        String ids(List<Node> ns){return String.join(" ",ns.stream().map(x->s(x.id)).toList());}
        void remove(Node n){for(Node kid:n.kids())remove(kid);note.send("DELETE",s(n.id));nodes.remove(n.id);if(selected==n.id)selected=0;if(drop==n.id)drop=0;}
        public String op(String name,String a,String b,String z){
            int h;try{h=n(a);}catch(NumberFormatException e){h=-1;}
            Node node=nodes.get(h);
            switch(name){
                case "ins":{Node parent=node==null?root:node;String[] q=fields(z);Node child=new Node(++next,at(q,0));child.open=has(at(q,1),"EXPANDED");child.bold=has(at(q,1),"BOLD");
                    List<Node> kids=parent.kids();int i=kids.size();if(b.equals("FIRST"))i=0;else if(b.equals("SORT")){i=0;while(i<kids.size()&&kids.get(i).text().compareToIgnoreCase(child.text())<=0)i++;}else if(!b.isEmpty()&&!b.equals("LAST")){int j=kids.indexOf(nodes.get(n(b)));if(j>=0)i=j+1;}
                    nodes.put(child.id,child);
                    mute=true;try{model.insertNodeInto(child,parent,i);if(parent.open&&ancestorsOpen(parent))tree.expandPath(parent.path());}finally{mute=false;}editor.reposition();draw.request();return s(child.id);}
                case "cd.on":draw.enable();return "1";
                case "cd.paint":paint(a);return "1";
                case "editCancel":editor.end(false,true);return "1";
                case "icons":icons.set(a,b);refresh();return "1";
                case "icon":if(node==null)return "0";String[] im=b.split(" +");node.img=n(im[0]);node.simg=im.length>1?n(im[1]):node.img;refresh();return "1";
                case "state":if(node==null)return "0";node.state=n(b);refresh();return "1";
                case "del":if(node==null)return "0";node.removeFromParent();remove(node);refresh();return "1";
                case "clear":for(Node kid:root.kids())remove(kid);root.removeAllChildren();nodes.clear();selected=drop=0;refresh();return "1";
                case "expand":if(node==null)return "0";boolean open=b.equals("TOGGLE")?!node.open:b.equals("EXPAND");if(open!=node.open){String detail=h+SEP+(open?"EXPANDED":"COLLAPSED");note.send("EXPANDING",detail);node.open=open;refresh();note.send("EXPANDED",detail);}return "1";
                case "find":{boolean go=n(b)==0;String search=a.toLowerCase(Locale.ROOT);for(Node k:walk(root,false)){if(!go){if(k.id==n(b))go=true;continue;}String t=k.text().toLowerCase(Locale.ROOT);if(z.equals("1")?t.startsWith(search):t.equals(search))return s(k.id);}return "0";}
                case "rel":if(node==null)return "0";if(b.equals("PARENT"))return s(id(node.parent()));if(b.equals("CHILD"))return node.getChildCount()==0?"0":s(id((Node)node.getChildAt(0)));
                    List<Node> siblings=b.endsWith("VISIBLE")?walk(root,true):node.parent().kids();int at=siblings.indexOf(node);if(at<0)return "0";int i=at+(b.startsWith("NEXT")?1:-1);return valid(i,siblings.size())?s(siblings.get(i).id):"0";
                case "kids":return ids((node==null?root:node).kids());
                case "order":{Node parent=node==null?root:node;List<Node> rest=parent.kids(), ordered=new ArrayList<>();for(String token:b.split(" +"))if(!token.isEmpty()){Node k=nodes.get(n(token));if(rest.remove(k))ordered.add(k);}ordered.addAll(rest);parent.removeAllChildren();for(Node k:ordered)parent.add(k);refresh();return "1";}
                case "special":return switch(a){case "ROOT"->root.getChildCount()==0?"0":s(id((Node)root.getChildAt(0)));case "SELECTED"->s(selected);case "DROPHIGHLIGHTED"->s(drop);case "FIRSTVISIBLE"->{int r=tree.getClosestRowForLocation(0,scroll.getViewport().getViewPosition().y);TreePath p=tree.getPathForRow(r);yield p==null?"0":s(id((Node)p.getLastPathComponent()));}default->"0";};
                case "drop":if(h!=0&&node==null)return "0";drop=h;tree.repaint();return "1";
                case "top":if(node==null)return "0";openParents(node);refresh();Rectangle bounds=tree.getPathBounds(node.path());if(bounds!=null)scroll.getViewport().setViewPosition(new Point(0,bounds.y));return "1";
                case "info":if(node==null)return "";List<String> flags=new ArrayList<>();if(node.open)flags.add("EXPANDED");if(node.bold)flags.add("BOLD");if(h==selected)flags.add("SELECTED");if(h==drop)flags.add("INDROP");return node.text()+SEP+node.getChildCount()+SEP+String.join(" ",flags);
                case "text":return node==null?"":node.text();
                case "modify":if(node==null)return "0";String[] change=fields(b);if(has(at(change,0),"T"))node.setUserObject(at(change,1));if(has(at(change,0),"O")){String opts=at(change,2);if(has(opts,"BOLD"))node.bold=true;else if(has(opts,"NOTBOLD"))node.bold=false;if(has(opts,"EXPANDED"))node.open=true;else if(has(opts,"NOTEXPANDED"))node.open=false;}refresh();return "1";
                case "select":if(h!=0&&node==null)return "0";if(node!=null)openParents(node);selectNotice(h,"UNKNOWN");refresh();return "1";
                case "hit":Point p=SwingUtilities.convertPoint(scroll,n(a),n(b),tree);TreePath path=tree.getClosestPathForLocation(p.x,p.y);if(path==null)return "0 NOWHERE";Rectangle bounds2=tree.getPathBounds(path);if(bounds2==null||p.y<bounds2.y||p.y>=bounds2.y+bounds2.height)return "0 NOWHERE";return id((Node)path.getLastPathComponent())+" "+(p.x<bounds2.x?"ONINDENT":p.x>=bounds2.x+bounds2.width?"ONRIGHT":"ONITEM ONLABEL");
                case "rect":if(node==null)return "";Rectangle rr=tree.getPathBounds(node.path());if(rr==null)return "";if(!b.equals("1")){rr.x=0;rr.width=tree.getWidth();}return rect(SwingUtilities.convertRectangle(tree,rr,scroll));
                default:throw missing("tv."+name);
            }
        }
        void sortChildren(Node parent,boolean recurse){List<Node> kids=parent.kids();kids.sort(Comparator.comparing(Node::text,String.CASE_INSENSITIVE_ORDER));parent.removeAllChildren();for(Node k:kids){parent.add(k);if(recurse)sortChildren(k,true);}}
        public String msg(int n,int w,int l){return switch(n){
            case 0x1106->s(indent==0?19:indent);
            case 0x1107->{indent=Math.max(0,w);if(tree.getUI() instanceof javax.swing.plaf.basic.BasicTreeUI ui){ui.setLeftChildIndent(indent/2);ui.setRightChildIndent(indent-indent/2);}refresh();yield "0";}
            case 0x1110->{int rh=tree.getRowHeight()>0?tree.getRowHeight():tree.getFontMetrics(tree.getFont()).getHeight();yield s(Math.max(1,scroll.getViewport().getExtentSize().height/Math.max(1,rh)));}
            case 0x1113->{Node parent=nodes.getOrDefault(l,root);sortChildren(parent,w!=0);refresh();yield "1";}
            case 0x110E,0x1141->{Node node=nodes.get(l);yield yes(node!=null&&begin(node));}
            case 0x1116->yes(editor.end(w==0,false));
            case 0x1105->s(nodes.size());
            case 0x1114->{Node node=nodes.get(l);if(node==null)yield "0";openParents(node);refresh();tree.scrollPathToVisible(node.path());yield "1";}
            default->throw missing("tree-view message "+n);
        };}
    }
    static final class Tabs implements View {
        final JTabbedPane tabs=new JTabbedPane();
        final List<String> labels=new ArrayList<>();
        final List<Integer> indices=new ArrayList<>();
        final RasterIcons icons;
        final Notice note;
        boolean mute;
        int minWidth=-1;
        Tabs(String opts,Notice note,Function<String,BufferedImage> images){
            this.icons=new RasterIcons(images);this.note=note;if(has(opts,"BOTTOM"))tabs.setTabPlacement(SwingConstants.BOTTOM);
            if(has(opts,"FOCUSNEVER"))tabs.setFocusable(false);                 // dev34: TCS_FOCUSNEVER
            if(has(opts,"MULTILINE"))tabs.setTabLayoutPolicy(JTabbedPane.WRAP_TAB_LAYOUT);
            tabs.addChangeListener(e->{if(!mute)changeNotice();});tabs.addKeyListener(new KeyAdapter(){public void keyPressed(KeyEvent e){note.send("KEYDOWN",s(SwingRenderer.virtualKey(e.getKeyCode())));}});
        }
        public JComponent main(){return tabs;}
        public JComponent component(){return tabs;}
        void changeNotice(){note.send("SELCHANGING","");note.send("SELCHANGE","");}
        void choose(int i,boolean notify){if(!valid(i,labels.size())||tabs.getSelectedIndex()==i)return;mute=true;try{if(notify)note.send("SELCHANGING","");tabs.setSelectedIndex(i);if(notify)note.send("SELCHANGE","");}finally{mute=false;}}
        void title(int i){tabs.setTitleAt(i,plain(labels.get(i)));Icon icon=icons.get(indices.get(i),"NORMAL");tabs.setIconAt(i,icon);if(minWidth>=0){JLabel l=new JLabel(plain(labels.get(i)),icon,SwingConstants.LEFT);l.setPreferredSize(new Dimension(Math.max(l.getPreferredSize().width,minWidth),l.getPreferredSize().height));tabs.setTabComponentAt(i,l);}else tabs.setTabComponentAt(i,null);}
        public String op(String name,String a,String b,String z){
            int i;try{i=n(a);}catch(NumberFormatException e){i=-1;}
            switch(name){
                case "ins":int j=insertAt(i,labels.size()),old=tabs.getSelectedIndex();mute=true;try{labels.add(j,b);indices.add(j,-1);tabs.insertTab(plain(b),null,new JPanel(null),null,j);title(j);tabs.setSelectedIndex(old<0?0:old>=j?old+1:old);}finally{mute=false;}return s(j);
                case "icons":icons.set(a,b);for(int k=0;k<labels.size();k++)title(k);return "1";
                case "icon":if(!valid(i,labels.size()))return "0";indices.set(i,n(b));title(i);return "1";
                case "text":return valid(i,labels.size())?labels.get(i):"";
                case "setText":if(!valid(i,labels.size()))return "0";labels.set(i,b);title(i);return "1";
                case "selectText":for(int k=0;k<labels.size();k++)if(labels.get(k).equalsIgnoreCase(a)||plain(labels.get(k)).equalsIgnoreCase(a)){choose(k,false);return s(k);}return "-1";
                case "outer":return rect(tabs.getBounds());
                case "itemRect":if(!valid(i,labels.size()))return "";tabs.doLayout();return rect(tabs.getBoundsAt(i));
                case "rect":tabs.doLayout();Component p=tabs.getSelectedComponent();if(p==null){Insets in=tabs.getInsets();return rect(new Rectangle(tabs.getX()+in.left+2,tabs.getY()+in.top+2,Math.max(0,tabs.getWidth()-in.left-in.right-4),Math.max(0,tabs.getHeight()-in.top-in.bottom-4)));}Rectangle r=p.getBounds();r.translate(tabs.getX()+2,tabs.getY()+2);r.width=Math.max(0,r.width-4);r.height=Math.max(0,r.height-4);return rect(r);
                default:throw missing("tab."+name);
            }
        }
        public String msg(int n,int w,int l){int old=tabs.getSelectedIndex();return switch(n){
            case 0x1304->s(labels.size());
            case 0x130B,0x132F->s(old);
            case 0x130C->{choose(w,false);yield s(old);}
            case 0x1330->{choose(w,true);yield "0";}
            case 0x1308->{if(!valid(w,labels.size()))yield "0";mute=true;try{labels.remove(w);indices.remove(w);tabs.removeTabAt(w);}finally{mute=false;}yield "1";}
            case 0x1309->{mute=true;try{labels.clear();indices.clear();tabs.removeAll();}finally{mute=false;}yield "1";}
            case 0x132C->s(tabs.getTabRunCount());
            case 0x1331->{int prev=minWidth;minWidth=l;for(int i=0;i<labels.size();i++)title(i);yield s(prev);}
            default->throw missing("tab message "+n);
        };}
    }
    private Views(){}
}
